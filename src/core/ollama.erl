-module(ollama).

%% The Ollama client: where it is, which model, and the two ways inky asks.
%%
%%   json(Messages, Schema, Opts)  one reply, constrained to a JSON schema
%%                                 and decoded -- for code that wants data
%%                                 (splitting a question, extracting facts)
%%   stream(Messages, Tools)       a streamed chat reply, for ollama_worker
%%
%% Settings: {ollama, [{url, ...}, {model, ...}]} in the inky app env.
%% Opts may override url, model and timeout (ms) per call.

-export([url/0, model/0, json/3, stream/2]).

-define(DEFAULT_URL, <<"http://localhost:11434/api/chat">>).
-define(DEFAULT_MODEL, <<"qwen2.5:7b">>).
-define(DEFAULT_TIMEOUT, 60000).
%% Long enough for a slow model to finish one streamed reply.
-define(STREAM_TIMEOUT, 280000).

url() -> bin(inky_env:get([ollama, url], ?DEFAULT_URL)).
model() -> bin(inky_env:get([ollama, model], ?DEFAULT_MODEL)).

-spec json([map()], map(), map()) -> {ok, term()} | {error, term()}.
json(Messages, Schema, Opts) ->
    Payload = #{<<"model">> => bin(maps:get(model, Opts, model())),
                <<"stream">> => false,
                %% Structured output: generation is constrained to the
                %% schema, so a small model can't wrap the JSON in chatter.
                <<"format">> => Schema,
                <<"options">> => #{<<"temperature">> => 0},
                <<"messages">> => Messages},
    case inky_http:request(post, maps:get(url, Opts, url()),
                           [{<<"content-type">>, <<"application/json">>}], json:encode(Payload),
                           #{recv_ms => maps:get(timeout, Opts, ?DEFAULT_TIMEOUT)}) of
        {ok, 200, Body} -> content(Body);
        {ok, Status, Body} -> {error, {http, Status, inky_http:truncate(Body)}};
        {error, _} = E -> E
    end.

%% Starts a streamed reply; the chunks arrive as hackney_response messages
%% to the caller.
-spec stream([map()], [map()]) -> {ok, hackney:client_ref()} | {error, term()}.
stream(Messages, Tools) ->
    Payload = maps:merge(#{<<"model">> => model(), <<"messages">> => Messages,
                           <<"stream">> => true},
                         case Tools of [] -> #{}; _ -> #{<<"tools">> => Tools} end),
    try hackney:request(post, url(), [], json:encode(Payload),
                        [async, {pool, false}, {recv_timeout, ?STREAM_TIMEOUT}]) of
        {ok, Ref} -> {ok, Ref};
        {error, Reason} -> {error, {ollama_connection_failed, Reason}}
    catch
        Class:Reason -> {error, {ollama_connection_failed, {Class, Reason}}}
    end.

%% Two layers of JSON: Ollama's envelope, and the model's answer as a string
%% inside message.content. Either can be malformed.
content(Body) ->
    try json:decode(Body) of
        #{<<"message">> := #{<<"content">> := Content}} when is_binary(Content) ->
            try {ok, json:decode(Content)}
            catch _:_ -> {error, {bad_content_json, inky_http:truncate(Content)}}
            end;
        Other ->
            {error, {unexpected_response, Other}}
    catch
        _:_ -> {error, {bad_envelope_json, inky_http:truncate(Body)}}
    end.

bin(B) when is_binary(B) -> B;
bin(L) -> unicode:characters_to_binary(L).
