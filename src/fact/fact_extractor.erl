-module(fact_extractor).

%% The event-driven half of the fact pipeline.
%%
%% inky_sensor is a *polling* behaviour -- inky_sensor_server owns a timer and
%% calls Mod:read/1 on an interval. Fact extraction fires when a message
%% arrives, not on a timer, so it doesn't belong there; fact_sensor is the
%% real inky_sensor and it watches this process rather than being it.
%%
%% observe/1 is always a cast. It is called from inky's receive loop (which
%% already blocks for minutes inside ollama_worker:ask/2) and from inside
%% ollama_worker:handle_call/3 -- a call back into this process from there
%% would be fine, but a call from here into ollama_worker would deadlock,
%% which is why enrichment (fact_llm) talks to Ollama directly instead.

-behaviour(gen_server).

-include("fact.hrl").

-export([start_link/0, observe/1, stats/0, extract/2]).

-export([init/1, handle_call/3, handle_cast/2, handle_info/2]).

-define(DEFAULT_MAX_TEXT_BYTES, 8192).

%% Facts scoring below this are thrown away rather than stored. 0 keeps
%% everything, which is the right setting while tuning the dictionaries.
-define(DEFAULT_MIN_CONFIDENCE, 20).

%% Cap on the enrichment backlog. Past this the oldest queued fact is dropped:
%% a queue that grows without bound just means the bot is remembering messages
%% from an hour ago while ignoring the one in front of it.
-define(DEFAULT_LLM_QUEUE_MAX, 50).

-record(state, {observed = 0,
                skipped = 0,
                facts = 0,
                dropped = 0,
                errors = 0,
                last_observed_at,
                last_fact_at,
                %% Enrichment: a queue of {FactId, Sentence, SpeakerName} and
                %% at most one in-flight request. One at a time on purpose --
                %% this shares a single local Ollama with the chat path, and
                %% fact extraction must never be the reason a reply is slow.
                queue = [],
                inflight,          %% undefined | {pid(), reference(), FactId}
                llm_ok = 0,
                llm_failed = 0,
                llm_dropped = 0}).

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% #{speaker := user | bot, username := binary(), chat_id := integer(),
%%   text := binary(), said_at := integer()}
-spec observe(map()) -> ok.
observe(Msg) when is_map(Msg) ->
    gen_server:cast(?MODULE, {observe, Msg}).

-spec stats() -> map().
stats() ->
    try
        gen_server:call(?MODULE, stats, 5000)
    catch
        _:_ -> #{error => extractor_down}
    end.

%%--------------------------------------------------------------------
%% gen_server
%%--------------------------------------------------------------------

init([]) ->
    %% Load the dictionaries here rather than leaving fact_dict to do it
    %% lazily, so the cost is paid at startup instead of on the first message
    %% -- and so that restarting this process (or editing priv/dict/*.txt and
    %% running reload:run()) is enough to pick up dictionary changes.
    case fact_dict:load() of
        ok -> ok;
        {error, Reason} -> io:format("FACT_EXTRACTOR: no dictionaries: ~p~n", [Reason])
    end,
    {ok, #state{}}.

handle_call(stats, _From, S) ->
    {reply, #{observed => S#state.observed,
              skipped => S#state.skipped,
              facts => S#state.facts,
              dropped => S#state.dropped,
              errors => S#state.errors,
              last_observed_at => S#state.last_observed_at,
              last_fact_at => S#state.last_fact_at,
              llm_enabled => fact_llm:enabled(),
              llm_queue => length(S#state.queue),
              llm_busy => S#state.inflight =/= undefined,
              llm_ok => S#state.llm_ok,
              llm_failed => S#state.llm_failed,
              llm_dropped => S#state.llm_dropped}, S};
handle_call(Request, _From, S) ->
    {reply, {error, {unknown_request, Request}}, S}.

%% Nothing in here may crash the process. A malformed sentence taking out the
%% extractor would show up to the user as a bot that has quietly gone deaf.
handle_cast({observe, Msg}, S) ->
    try
        {noreply, do_observe(Msg, S)}
    catch
        C:E:St ->
            io:format("FACT_EXTRACTOR: ~p:~p~n~p~n", [C, E, St]),
            {noreply, S#state{errors = S#state.errors + 1}}
    end;
handle_cast(_Msg, S) ->
    {noreply, S}.

%% The worker reports its result and then exits; the DOWN that follows is what
%% actually frees the slot. Keeping those two steps separate means a worker
%% that dies *without* reporting -- killed, out of memory, a bug in enrich/2 --
%% still releases the queue instead of wedging it forever.
handle_info({llm_result, Pid, Id, Result}, #state{inflight = {Pid, _Ref, Id}} = S) ->
    {noreply, apply_enrichment(Id, Result, S)};

handle_info({'DOWN', Ref, process, Pid, Reason}, #state{inflight = {Pid, Ref, _Id}} = S) ->
    S1 = case Reason of
             normal ->
                 S;
             _ ->
                 io:format("FACT_LLM: worker died: ~p~n", [Reason]),
                 S#state{llm_failed = S#state.llm_failed + 1}
         end,
    {noreply, pump(S1#state{inflight = undefined})};

%% A stale reply from a worker we already gave up on.
handle_info({llm_result, _Pid, _Id, _Result}, S) ->
    {noreply, S};
handle_info({'DOWN', _Ref, process, _Pid, _Reason}, S) ->
    {noreply, S};

handle_info(_Info, S) ->
    {noreply, S}.

%%--------------------------------------------------------------------
%% Extraction
%%--------------------------------------------------------------------

do_observe(Msg, S0) ->
    Text = maps:get(text, Msg, <<>>),
    S = S0#state{observed = S0#state.observed + 1,
                 last_observed_at = erlang:system_time(second)},
    case skip_reason(Text) of
        {skip, Why} ->
            io:format("FACT_EXTRACTOR: skipped (~p)~n", [Why]),
            S#state{skipped = S#state.skipped + 1};
        ok ->
            Ctx = context(Msg),
            Min = min_confidence(),
            All = fact_rules:extract_all(Text, Ctx),
            {Keep, Drop} = lists:partition(
                             fun(F) -> F#fact.confidence >= Min end, All),
            [fact_store:put(F) || F <- Keep],
            S1 = S#state{dropped = S#state.dropped + length(Drop)},
            S2 = case Keep of
                     [] -> S1;
                     _  -> S1#state{facts = S1#state.facts + length(Keep),
                                    last_fact_at = erlang:system_time(second)}
                 end,
            enqueue(Keep, S2)
    end.

%%--------------------------------------------------------------------
%% LLM enrichment
%%--------------------------------------------------------------------

%% Only facts the rules left holes in are worth a round trip; a fully filled
%% fact has nothing for the model to add.
enqueue(Facts, S) ->
    case fact_llm:enabled() of
        false ->
            S;
        true ->
            Items = [{F#fact.id, F#fact.text, F#fact.username}
                     || F <- Facts, has_gaps(F)],
            case Items of
                [] -> S;
                _ -> pump(push(Items, S))
            end
    end.

has_gaps(#fact{who = W, what = Wh, when_text = Wn, where = Wr, how = H, why = Y}) ->
    lists:any(fun(V) -> V =:= undefined end, [W, Wh, Wn, Wr, H, Y]).

push(Items, S) ->
    Queued = S#state.queue ++ Items,
    Max = llm_queue_max(),
    case length(Queued) - Max of
        Over when Over > 0 ->
            S#state{queue = lists:nthtail(Over, Queued),
                    llm_dropped = S#state.llm_dropped + Over};
        _ ->
            S#state{queue = Queued}
    end.

pump(#state{inflight = Inflight} = S) when Inflight =/= undefined ->
    S;
pump(#state{queue = []} = S) ->
    S;
pump(#state{queue = [{Id, Text, Speaker} | Rest]} = S) ->
    Parent = self(),
    {Pid, Ref} = spawn_monitor(
                   fun() ->
                       Parent ! {llm_result, self(), Id,
                                 fact_llm:enrich(Text, Speaker)}
                   end),
    S#state{queue = Rest, inflight = {Pid, Ref, Id}}.

apply_enrichment(Id, {ok, Slots}, S) when map_size(Slots) > 0 ->
    Override = llm_override(),
    fact_store:update(Id, fun(F) -> merge(F, Slots, Override) end),
    S#state{llm_ok = S#state.llm_ok + 1};
apply_enrichment(_Id, {ok, _Empty}, S) ->
    S#state{llm_ok = S#state.llm_ok + 1};
apply_enrichment(_Id, {error, Reason}, S) ->
    io:format("FACT_LLM: ~p~n", [Reason]),
    S#state{llm_failed = S#state.llm_failed + 1}.

%% The rules win by default: they are deterministic and quote the sentence
%% verbatim, while the model is guessing. created_at is never rewritten --
%% the creation stamp belongs to the original observation, not to the moment
%% we got around to enriching it. source becomes `merged' so the two are
%% always tellable apart after the fact.
merge(#fact{} = F, Slots, Override) ->
    Pick = fun(Current, Key) ->
               case maps:get(Key, Slots, undefined) of
                   undefined -> Current;
                   New when Current =:= undefined -> New;
                   New when Override -> New;
                   _ -> Current
               end
           end,
    WhenText = Pick(F#fact.when_text, when_text),
    F#fact{who = Pick(F#fact.who, who),
           what = Pick(F#fact.what, what),
           when_text = WhenText,
           when_at = resolve_when(F, WhenText),
           where = Pick(F#fact.where, where),
           how = Pick(F#fact.how, how),
           why = Pick(F#fact.why, why),
           source = merged}.

resolve_when(#fact{when_at = At}, _) when At =/= undefined -> At;
resolve_when(_F, undefined) -> undefined;
resolve_when(#fact{said_at = SaidAt}, WhenText) ->
    fact_time:resolve(WhenText, SaidAt).

context(Msg) ->
    Now = erlang:system_time(second),
    #{speaker  => maps:get(speaker, Msg, user),
      username => maps:get(username, Msg, <<"unknown">>),
      chat_id  => maps:get(chat_id, Msg, undefined),
      said_at  => maps:get(said_at, Msg, Now),
      created_at => Now}.

%% Command text is instruction to the bot, not something the user is telling
%% it about the world, so it never becomes a fact.
skip_reason(Text) when not is_binary(Text) ->
    {skip, not_binary};
%% Telegram sends valid UTF-8, but a corrupted update or a hand-built test
%% message need not. Reject it up front: string:trim/1 raises badarg on
%% invalid encoding, and letting the catch-all in handle_cast/2 mop that up
%% works but logs a stacktrace for what is really just unusable input.
skip_reason(Text) when byte_size(Text) > 0 ->
    case unicode:characters_to_binary(Text) of
        Valid when is_binary(Valid) -> check_length(Valid);
        _ -> {skip, bad_encoding}
    end;
skip_reason(_) ->
    {skip, empty}.

check_length(Text) ->
    case string:trim(Text) of
        <<>> ->
            {skip, empty};
        Trimmed ->
            case byte_size(Text) > max_text_bytes() of
                true ->
                    {skip, too_long};
                false ->
                    case is_command(iolist_to_binary(string:lowercase(Trimmed))) of
                        true -> {skip, command};
                        false -> ok
                    end
            end
    end.

is_command(<<"/", _/binary>>) -> true;
is_command(<<"execute:", _/binary>>) -> true;
is_command(_) -> false.

extract(Text, Ctx) ->
    Min = min_confidence(),
    [F || F <- fact_rules:extract_all(Text, Ctx), F#fact.confidence >= Min].

max_text_bytes() ->
    cfg(max_text_bytes, ?DEFAULT_MAX_TEXT_BYTES).

min_confidence() ->
    cfg(min_confidence, ?DEFAULT_MIN_CONFIDENCE).

llm_queue_max() ->
    cfg(llm_queue_max, ?DEFAULT_LLM_QUEUE_MAX).

llm_override() ->
    cfg(llm_override, false) =:= true.

cfg(Key, Default) ->
    case application:get_env(inky, fact_extractor) of
        {ok, Props} when is_list(Props) -> proplists:get_value(Key, Props, Default);
        _ -> Default
    end.
