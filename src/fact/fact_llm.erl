-module(fact_llm).

%% Optional second extraction pass: hand a sentence to Ollama and ask for the
%% six slots as JSON, to fill in what the rules could not.
%%
%% This deliberately does NOT go through ollama_worker. Two reasons, both
%% fatal:
%%
%%   - ollama_worker is a single gen_server whose ask/2 blocks its caller for
%%     up to 300s. Routing enrichment through it would queue every fact behind
%%     live chat, and every chat message behind a backlog of facts.
%%   - fact_extractor is fed from inside ollama_worker:handle_call/3. A call
%%     back into ollama_worker from that path deadlocks outright.
%%
%% So this module owns its own non-streaming HTTP request. It is meant to run
%% in a short-lived process spawned by fact_extractor, one at a time.

-export([enrich/2, enabled/0, model/0]).

-define(DEFAULT_URL, <<"http://localhost:11434/api/chat">>).
-define(DEFAULT_MODEL, <<"qwen2.5:7b">>).
-define(DEFAULT_TIMEOUT, 60000).
-define(MAX_SLOT_BYTES, 300).

-define(SLOTS, [<<"who">>, <<"what">>, <<"when">>, <<"where">>,
                <<"how">>, <<"why">>]).

-spec enabled() -> boolean().
enabled() -> cfg(llm_enrich, false) =:= true.

-spec model() -> binary().
model() -> to_bin(cfg(llm_model, ?DEFAULT_MODEL)).

%% Returns a map keyed by the atoms who/what/when/where/how/why, holding only
%% the slots the model actually filled. Never raises -- the caller is a
%% throwaway process whose crash would just look like a silent failure.
-spec enrich(binary(), binary()) -> {ok, map()} | {error, term()}.
enrich(Sentence, SpeakerName) ->
    try
        request(Sentence, SpeakerName)
    catch
        C:E -> {error, {C, E}}
    end.

request(Sentence, SpeakerName) ->
    Payload = #{<<"model">> => model(),
                <<"stream">> => false,
                %% Ollama's structured-output mode: constrain generation to
                %% this schema so we get JSON back instead of a small model's
                %% idea of a helpful preamble.
                <<"format">> => format_schema(),
                <<"options">> => #{<<"temperature">> => 0},
                <<"messages">> => [system_message(SpeakerName),
                                   #{<<"role">> => <<"user">>,
                                     <<"content">> => Sentence}]},
    Options = [{recv_timeout, timeout()}, {connect_timeout, 5000}, with_body],
    case hackney:request(post, url(), [], json:encode(Payload), Options) of
        {ok, 200, _Headers, Body} -> decode(Body);
        {ok, Status, _Headers, Body} -> {error, {http, Status, truncate(Body, 200)}};
        {error, Reason} -> {error, Reason}
    end.

system_message(SpeakerName) ->
    #{<<"role">> => <<"system">>,
      <<"content">> =>
          <<"Extract facts from the sentence the user sends. Fill only the "
            "fields the sentence actually states. Leave a field as null "
            "rather than guessing, and never invent a detail that is not "
            "there. Quote the sentence's own wording. The speaker is \"",
            SpeakerName/binary,
            "\"; resolve \"I\", \"me\" and \"my\" to that name. "
            "who: the person or thing the sentence is about. "
            "what: what happened, as a short verb phrase. "
            "when: the time expression exactly as written. "
            "where: the place. how: the means or method. "
            "why: the reason or cause.">>}.

format_schema() ->
    Nullable = #{<<"type">> => [<<"string">>, <<"null">>]},
    #{<<"type">> => <<"object">>,
      <<"properties">> => maps:from_list([{S, Nullable} || S <- ?SLOTS]),
      <<"required">> => ?SLOTS}.

%%--------------------------------------------------------------------
%% Response handling
%%--------------------------------------------------------------------

%% Two layers of JSON: the Ollama envelope, and the model's answer as a string
%% inside message.content. Either can be malformed -- a small model under a
%% schema still occasionally emits something that does not parse.
decode(Body) ->
    case safe_json(Body) of
        {ok, #{<<"message">> := #{<<"content">> := Content}}} ->
            case safe_json(Content) of
                {ok, Map} when is_map(Map) -> {ok, slots(Map)};
                {ok, Other} -> {error, {not_an_object, Other}};
                {error, R} -> {error, {bad_content_json, R}}
            end;
        {ok, Other} ->
            {error, {unexpected_response, Other}};
        {error, R} ->
            {error, {bad_envelope_json, R}}
    end.

safe_json(Bin) ->
    try
        {ok, json:decode(Bin)}
    catch
        C:E -> {error, {C, E}}
    end.

%% Keep only the six known keys, only when they carry usable text. `null',
%% empty strings and the literal words models emit when they mean "nothing"
%% all become absent rather than a slot reading "unknown".
slots(Map) ->
    maps:from_list(
      lists:flatmap(fun(Key) ->
                        case clean(maps:get(Key, Map, null)) of
                            undefined -> [];
                            Value -> [{slot_atom(Key), Value}]
                        end
                    end, ?SLOTS)).

slot_atom(<<"who">>) -> who;
slot_atom(<<"what">>) -> what;
slot_atom(<<"when">>) -> when_text;
slot_atom(<<"where">>) -> where;
slot_atom(<<"how">>) -> how;
slot_atom(<<"why">>) -> why.

clean(null) -> undefined;
clean(undefined) -> undefined;
clean(V) when is_number(V) -> clean(to_bin(io_lib:format("~p", [V])));
clean(V) when is_list(V) -> clean(to_bin(V));
clean(V) when is_binary(V) ->
    case iolist_to_binary(string:trim(V)) of
        <<>> -> undefined;
        Trimmed -> reject_placeholder(Trimmed)
    end;
clean(_) -> undefined.

reject_placeholder(V) ->
    Lower = iolist_to_binary(string:lowercase(V)),
    case lists:member(Lower, [<<"null">>, <<"none">>, <<"n/a">>, <<"na">>,
                              <<"unknown">>, <<"unspecified">>, <<"not stated">>,
                              <<"not specified">>, <<"nothing">>, <<"-">>]) of
        true -> undefined;
        false -> truncate(V, ?MAX_SLOT_BYTES)
    end.

truncate(B, Max) when byte_size(B) =< Max -> B;
truncate(B, Max) -> <<(binary:part(B, 0, Max))/binary, "...">>.

%%--------------------------------------------------------------------
%% Config
%%--------------------------------------------------------------------

url() -> to_bin(cfg(llm_url, ?DEFAULT_URL)).
timeout() -> cfg(llm_timeout, ?DEFAULT_TIMEOUT).

cfg(Key, Default) ->
    case application:get_env(inky, fact_extractor) of
        {ok, Props} when is_list(Props) -> proplists:get_value(Key, Props, Default);
        _ -> Default
    end.

to_bin(B) when is_binary(B) -> B;
to_bin(L) -> iolist_to_binary(L).
