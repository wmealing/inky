-module(inky_split).

%% Compound messages: "who's not home, and what's the weather tomorrow?"
%%
%% A small model handed two questions and two tools tends to answer one and
%% forget the other. So a message that looks compound is first split by the
%% model into standalone questions ("will it rain there?" becomes "will it
%% rain in Richlands?"), and ollama_worker answers each in turn through the
%% normal path, each with its own keyword-matched tools.
%%
%% The split is a separate short request with JSON output and no tools. Any
%% doubt -- not compound-looking, a bad reply, one part, too many -- leaves
%% the message whole, which is exactly the old behaviour.

-export([parts/3]).
%% Pure, for tests.
-export([looks_compound/1, parse/2]).

-define(MAX_PARTS, 5).
-define(TIMEOUT_MS, 30000).
-define(HTTP_OPTS, [with_body, {connect_timeout, 5000}, {recv_timeout, ?TIMEOUT_MS},
                    {pool, false}]).

%% The questions in Text, or [Text] when it is one (or when unsure).
-spec parts(binary(), binary(), binary()) -> [binary(), ...].
parts(Text, Model, Url) ->
    case looks_compound(Text) of
        false ->
            [Text];
        true ->
            case ask(Text, Model, Url) of
                {ok, Content} ->
                    Parts = parse(Content, Text),
                    length(Parts) > 1 andalso io:format("SPLIT: ~p~n", [Parts]),
                    Parts;
                {error, Reason} ->
                    io:format("SPLIT: failed (~p), answering it whole~n", [Reason]),
                    [Text]
            end
    end.

%% Cheap gate for the extra request: a joining word, a second question
%% mark, or a comma before a question word. "Is it hot and humid?" passes
%% too; the model then returns it whole.
-spec looks_compound(binary()) -> boolean().
looks_compound(Text) ->
    T = string:lowercase(Text),
    Marks = length(binary:matches(T, <<"?">>)),
    Marks >= 2
        orelse re:run(T, "\\b(and|also|plus|then)\\b|;", [unicode]) =/= nomatch
        orelse re:run(T, ",\\s*(what|who|where|when|why|how|is|are|can|could|will|would|"
                         "do|does|did|tell|show|check|give)\\b", [unicode]) =/= nomatch.

%% The parts in the model's reply, or [Original] if it isn't a usable split.
-spec parse(binary(), binary()) -> [binary(), ...].
parse(Content, Original) ->
    try json:decode(Content) of
        #{<<"questions">> := Qs} when is_list(Qs) ->
            Parts = [P || Q <- Qs, is_binary(Q), P <- [string:trim(Q)], P =/= <<>>],
            Len = lists:sum([byte_size(P) || P <- Parts]),
            case length(Parts) of
                N when N >= 2, N =< ?MAX_PARTS,
                       %% Restating references adds a little; much more
                       %% means it answered or invented instead of splitting.
                       Len =< 2 * byte_size(Original) + 80 ->
                    Parts;
                _ ->
                    [Original]
            end;
        _ ->
            [Original]
    catch
        _:_ -> [Original]
    end.

ask(Text, Model, Url) ->
    Schema = #{<<"type">> => <<"object">>,
               <<"properties">> => #{<<"questions">> => #{<<"type">> => <<"array">>,
                                                          <<"items">> => #{<<"type">> => <<"string">>}}},
               <<"required">> => [<<"questions">>]},
    Body = json:encode(#{<<"model">> => Model,
                         <<"stream">> => false,
                         <<"format">> => Schema,
                         <<"options">> => #{<<"temperature">> => 0},
                         <<"messages">> => [system() | examples()] ++ [user(Text)]}),
    try hackney:request(post, Url, [{<<"content-type">>, <<"application/json">>}], Body,
                        ?HTTP_OPTS) of
        {ok, 200, _, Resp} ->
            case json:decode(Resp) of
                #{<<"message">> := #{<<"content">> := C}} when is_binary(C) -> {ok, C};
                Other -> {error, {unexpected, Other}}
            end;
        {ok, Status, _, Resp} -> {error, {http, Status, Resp}};
        {error, Reason} -> {error, Reason}
    catch
        Class:Reason -> {error, {Class, Reason}}
    end.

system() ->
    #{<<"role">> => <<"system">>,
      <<"content">> =>
          <<"Split the user's message into the separate questions or requests it "
            "contains, so that each can be answered on its own. Rewrite each one to "
            "stand alone: replace words like there, it, they or that with what they "
            "refer to. Otherwise keep the user's own words. Do not answer anything, "
            "and do not add or drop anything. If the message is a single question or "
            "request, return just that one, unchanged. Reply only with JSON: "
            "{\"questions\": [...]}">>}.

%% A few worked examples: a 7B model splits far more reliably with them,
%% and the single-question ones teach it to leave those alone.
examples() ->
    lists:append(
      [[user(Q), #{<<"role">> => <<"assistant">>,
                   <<"content">> => iolist_to_binary(json:encode(#{<<"questions">> => A}))}]
       || {Q, A} <- [{<<"who's home and what's the weather like tomorrow?">>,
                      [<<"who's home?">>, <<"what's the weather like tomorrow?">>]},
                     {<<"is it hot and humid in Brisbane?">>,
                      [<<"is it hot and humid in Brisbane?">>]},
                     {<<"what's the weather in Richlands, and will it rain there on Monday?">>,
                      [<<"what's the weather in Richlands?">>,
                       <<"will it rain in Richlands on Monday?">>]},
                     {<<"start the dryer then tell me how much disk space is free">>,
                      [<<"start the dryer">>, <<"how much disk space is free?">>]},
                     {<<"tell me a joke about cats and dogs">>,
                      [<<"tell me a joke about cats and dogs">>]}]]).

user(Text) ->
    #{<<"role">> => <<"user">>, <<"content">> => Text}.
