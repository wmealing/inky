-module(fact_store).

%% Persistent home for extracted facts.
%%
%% This gen_server exists to *own* the DETS table, not to serialise access to
%% it. A DETS table is owned by whichever process opened it and closes when
%% that process dies, so somebody has to hold it open for the node's lifetime
%% -- that's all this process does.
%%
%% Writes go through the server as casts, because the callers (fact_extractor,
%% fed straight off the Telegram receive path) must never block on disk.
%% Reads run in the caller's process: DETS is node-global once open and
%% serialises internally, and inky_sensor_server runs Mod:read/1 in a
%% *spawned* process, so fact_sensor could not rely on owning anything anyway.
%%
%% select/1 scans the whole table. That is the right call at this volume --
%% this is a single-user bot producing thousands of facts, not millions. If
%% it ever stops being fast enough, build an ETS keyword index from DETS at
%% init/1; don't build it before then.

-behaviour(gen_server).

-include("fact.hrl").

-export([start_link/0,
         put/1, update/2,
         select/1, recent/1, all/0, count/0, stats/0, available/0, wipe/0]).

-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-define(TABLE, inky_facts).
-define(DEFAULT_FILE, "data/facts.dets").
-define(DEFAULT_LIMIT, 20).

-record(state, {file}).

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec put(#fact{}) -> ok.
put(#fact{} = Fact) ->
    gen_server:cast(?MODULE, {put, Fact}).

%% Read-modify-write under the owner process, so two enrichment results for
%% the same fact can't clobber each other. Fun returning `skip' leaves the
%% record alone (used when a fact was deleted out from under an in-flight
%% enrichment).
-spec update(term(), fun((#fact{}) -> #fact{} | skip)) -> ok.
update(Id, Fun) when is_function(Fun, 1) ->
    gen_server:cast(?MODULE, {update, Id, Fun}).

%% Opts: since, until (epoch seconds, matched against said_at)
%%       speaker (user | bot | any), who (binary, case-insensitive substring)
%%       keywords ([binary()], all must be present)
%%       limit (default 20), order (newest | oldest)
-spec select(map()) -> [#fact{}].
select(Opts) when is_map(Opts) ->
    case safe_select(match_spec(Opts)) of
        {error, Reason} ->
            io:format("FACT_STORE: select failed: ~p~n", [Reason]),
            [];
        Facts ->
            Filtered = post_filter(Facts, Opts),
            Ordered  = order(Filtered, maps:get(order, Opts, newest)),
            take(Ordered, maps:get(limit, Opts, ?DEFAULT_LIMIT))
    end.

-spec recent(pos_integer()) -> [#fact{}].
recent(N) -> select(#{limit => N}).

-spec all() -> [#fact{}].
all() -> select(#{limit => infinity, order => oldest}).

-spec count() -> non_neg_integer() | undefined.
count() ->
    case dets:info(?TABLE, size) of
        N when is_integer(N) -> N;
        _ -> undefined
    end.

%% Everything fact_sensor needs, in one table scan.
-spec stats() -> map().
stats() ->
    Now = erlang:system_time(second),
    Empty = #{total => 0, last_hour => 0, last_day => 0,
              by_speaker => #{}, by_source => #{}, slots => #{},
              unenriched => 0, oldest => undefined, newest => undefined},
    case try dets:foldl(fun(F, Acc) -> tally(F, Now, Acc) end, Empty, ?TABLE)
         catch _:Crash -> {error, Crash}
         end of
        {error, Reason}  -> #{error => Reason};
        Acc              -> Acc#{file_size => file_size()}
    end.

%% Debug helper. Deliberately not exposed as a tool -- nothing the model can
%% reach should be able to empty the store.
-spec wipe() -> ok | {error, term()}.
wipe() -> gen_server:call(?MODULE, wipe, 30000).

%%--------------------------------------------------------------------
%% gen_server
%%--------------------------------------------------------------------

init([]) ->
    process_flag(trap_exit, true),
    File = file_path(),
    ok = filelib:ensure_dir(File),
    case dets:open_file(?TABLE, [{file, File},
                                 {type, set},
                                 {keypos, #fact.id},
                                 {auto_save, 60000},
                                 {repair, true}]) of
        {ok, ?TABLE} ->
            io:format("FACT_STORE: open ~s (~p facts)~n", [File, count()]),
            {ok, #state{file = File}};
        {error, Reason} ->
            {stop, {dets_open_failed, File, Reason}}
    end.

handle_call(wipe, _From, State) ->
    {reply, dets:delete_all_objects(?TABLE), State};
handle_call(Request, _From, State) ->
    {reply, {error, {unknown_request, Request}}, State}.

handle_cast({put, Fact}, State) ->
    case dets:insert(?TABLE, Fact) of
        ok -> ok;
        {error, R} -> io:format("FACT_STORE: insert failed: ~p~n", [R])
    end,
    {noreply, State};

handle_cast({update, Id, Fun}, State) ->
    case dets:lookup(?TABLE, Id) of
        [Old] ->
            case try Fun(Old) catch Class:Reason -> {Class, Reason} end of
                #fact{} = New -> dets:insert(?TABLE, New);
                skip          -> ok;
                Other         -> io:format("FACT_STORE: bad update: ~p~n", [Other])
            end;
        _ ->
            ok
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    try dets:close(?TABLE) catch _:_ -> ok end,
    ok.

%%--------------------------------------------------------------------
%% Querying
%%--------------------------------------------------------------------

%% Cheap fields (timestamps, speaker) are filtered by the match spec; `who'
%% and `keywords' need substring/list logic that match specs can't express,
%% so they're handled in post_filter/2.
match_spec(Opts) ->
    Head = #fact{said_at = '$1', speaker = '$2', _ = '_'},
    Guards = lists:flatten([
        case maps:get(since, Opts, undefined) of
            undefined -> [];
            S -> [{'>=', '$1', S}]
        end,
        case maps:get(until, Opts, undefined) of
            undefined -> [];
            U -> [{'=<', '$1', U}]
        end,
        case maps:get(speaker, Opts, any) of
            any -> [];
            undefined -> [];
            Sp -> [{'==', '$2', Sp}]
        end
    ]),
    [{Head, Guards, ['$_']}].

%% Reasons are reduced to a bare class before being logged. The common
%% failure here is "table not open", which dets reports as a badarg carrying
%% the entire match spec and a stacktrace -- thirty lines of noise for a
%% condition that is fully described by two words.
safe_select(Spec) ->
    try dets:select(?TABLE, Spec) of
        Facts when is_list(Facts) -> Facts;
        {error, Reason} -> {error, reason(Reason)};
        Other -> {error, {unexpected, Other}}
    catch
        _:Reason -> {error, reason(Reason)}
    end.

reason(_) ->
    case available() of
        false -> store_not_open;
        true -> select_failed
    end.

%% Whether the store is actually usable, as opposed to merely empty. The two
%% look identical from select/1, and callers need to tell them apart before
%% telling the user their facts are gone.
-spec available() -> boolean().
available() ->
    is_pid(whereis(?MODULE)) andalso dets:info(?TABLE, size) =/= undefined.

post_filter(Facts, Opts) ->
    Who = normalise(maps:get(who, Opts, undefined)),
    Keys = [K || K <- maps:get(keywords, Opts, []), K =/= <<>>],
    [F || F <- Facts, matches_who(F, Who), matches_keywords(F, Keys)].

matches_who(_F, undefined) -> true;
matches_who(#fact{who = undefined}, _Who) -> false;
matches_who(#fact{who = W}, Who) ->
    binary:match(normalise(W), Who) =/= nomatch.

%% All requested keywords must be present. Matched against the indexed
%% keyword list *and* the raw sentence, so a query word that got stopword-ed
%% or stemmed away still finds its fact.
matches_keywords(_F, []) -> true;
matches_keywords(#fact{keywords = Ks, text = Text}, Query) ->
    Hay = normalise(Text),
    lists:all(fun(Q) ->
                  lists:member(Q, Ks) orelse binary:match(Hay, Q) =/= nomatch
              end, Query).

order(Facts, oldest) -> lists:keysort(#fact.id, Facts);
order(Facts, _newest) -> lists:reverse(lists:keysort(#fact.id, Facts)).

take(Facts, infinity) -> Facts;
take(Facts, N) when is_integer(N), N > 0 -> lists:sublist(Facts, N);
take(Facts, _) -> lists:sublist(Facts, ?DEFAULT_LIMIT).

normalise(undefined) -> undefined;
normalise(B) when is_binary(B) -> iolist_to_binary(string:lowercase(B));
normalise(L) when is_list(L) -> normalise(iolist_to_binary(L));
normalise(_) -> undefined.

%%--------------------------------------------------------------------
%% Stats
%%--------------------------------------------------------------------

tally(#fact{} = F, Now, Acc) ->
    Age = Now - F#fact.said_at,
    A1 = Acc#{total => maps:get(total, Acc) + 1,
              last_hour => bump_if(Age =< 3600, maps:get(last_hour, Acc)),
              last_day  => bump_if(Age =< 86400, maps:get(last_day, Acc)),
              by_speaker => bump_key(F#fact.speaker, maps:get(by_speaker, Acc)),
              by_source  => bump_key(F#fact.source, maps:get(by_source, Acc)),
              slots      => tally_slots(F, maps:get(slots, Acc)),
              unenriched => bump_if(F#fact.source =:= rule, maps:get(unenriched, Acc))},
    A2 = A1#{oldest => min_def(maps:get(oldest, A1), F#fact.said_at)},
    A2#{newest => max_def(maps:get(newest, A2), F#fact.said_at)}.

tally_slots(F, Slots) ->
    lists:foldl(fun({Name, Val}, Acc) ->
                    bump_if(Val =/= undefined, Name, Acc)
                end, Slots,
                [{who, F#fact.who}, {what, F#fact.what},
                 {'when', F#fact.when_text}, {where, F#fact.where},
                 {how, F#fact.how}, {why, F#fact.why}]).

bump_if(true, N) -> N + 1;
bump_if(false, N) -> N.

bump_if(true, Key, Map) -> bump_key(Key, Map);
bump_if(false, _Key, Map) -> Map.

bump_key(undefined, Map) -> Map;
bump_key(Key, Map) -> maps:update_with(Key, fun(N) -> N + 1 end, 1, Map).

min_def(undefined, V) -> V;
min_def(A, B) -> min(A, B).

max_def(undefined, V) -> V;
max_def(A, B) -> max(A, B).

file_size() ->
    case dets:info(?TABLE, file_size) of
        N when is_integer(N) -> N;
        _ -> undefined
    end.

%%--------------------------------------------------------------------
%% Config
%%--------------------------------------------------------------------

%% Relative to the release's working directory, NOT code:priv_dir/1 -- priv
%% is read-only in a prod release and gets replaced wholesale on upgrade.
file_path() ->
    case application:get_env(inky, fact_store) of
        {ok, Props} when is_list(Props) ->
            proplists:get_value(file, Props, ?DEFAULT_FILE);
        _ ->
            ?DEFAULT_FILE
    end.
