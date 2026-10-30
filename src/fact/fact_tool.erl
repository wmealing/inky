-module(fact_tool).

%% Lets the model search the fact store. Without this the whole pipeline is
%% write-only: facts accumulate on disk and nothing can ever ask about them.
%%
%% interpret/0 is true, so ollama_worker feeds the rows back through the model
%% for a second pass and the user gets prose rather than a column of slots.

-behaviour(inky_tool).

-include("fact.hrl").

-export([name/0, schema/0, matches/1, interpret/0, dispatch/1]).

-define(MAX_LIMIT, 50).
-define(DEFAULT_LIMIT, 15).

name() ->
    <<"recall_facts">>.

interpret() ->
    true.

%% Kept narrow on purpose. inky_tools only offers a tool when its keywords
%% appear in the user's message, and a memory tool that fires on every
%% sentence containing "what" would be offered constantly.
matches(Content) ->
    Keys = [<<"remember">>, <<"recall">>, <<"remind me what">>,
            <<"did i say">>, <<"did i tell">>, <<"did i mention">>,
            <<"what did i">>, <<"when did i">>, <<"where did i">>,
            <<"who said">>, <<"what did you">>,
            <<"fact">>, <<"facts">>, <<"last time">>, <<"earlier">>,
            <<"memory">>, <<"forgot">>],
    lists:any(fun(K) -> binary:match(Content, K) =/= nomatch end, Keys).

schema() ->
    #{<<"type">> => <<"function">>,
      <<"function">> =>
          #{<<"name">> => name(),
            <<"description">> =>
                <<"Search things the user has said in past conversations, and "
                  "things you said back. Each stored fact records who, what, "
                  "when, where, how and why, plus the sentence it came from "
                  "and when it was recorded. Use this whenever the user asks "
                  "what was said before, or refers to something earlier that "
                  "is not in the current conversation.">>,
            <<"parameters">> =>
                #{<<"type">> => <<"object">>,
                  <<"properties">> =>
                      #{<<"query">> =>
                            #{<<"type">> => <<"string">>,
                              <<"description">> =>
                                  <<"Words to search for, e.g. \"pump\" or "
                                    "\"fence paddock\". All words must appear.">>},
                        <<"who">> =>
                            #{<<"type">> => <<"string">>,
                              <<"description">> =>
                                  <<"Only facts about this person.">>},
                        <<"speaker">> =>
                            #{<<"type">> => <<"string">>,
                              <<"enum">> => [<<"user">>, <<"bot">>, <<"any">>],
                              <<"description">> =>
                                  <<"Who said it. Defaults to the user.">>},
                        <<"since">> =>
                            #{<<"type">> => <<"string">>,
                              <<"description">> =>
                                  <<"How far back to look: \"24h\", \"7d\", "
                                    "\"3w\", \"6m\". Defaults to all time.">>},
                        <<"limit">> =>
                            #{<<"type">> => <<"integer">>,
                              <<"description">> =>
                                  <<"How many facts to return, at most 50.">>}}}}}.

%%--------------------------------------------------------------------
%% Dispatch
%%--------------------------------------------------------------------

dispatch(Args) ->
    case fact_store:available() of
        false ->
            %% Say so plainly. "Nothing recorded" here would be a lie the
            %% model would then repeat to the user, who would reasonably
            %% conclude their history had been lost.
            <<"The fact store is not available right now, so I cannot look "
              "anything up. Nothing has been lost - it is a storage problem, "
              "not an empty memory.">>;
        true ->
            Opts = opts(Args),
            case fact_store:select(Opts) of
                [] -> nothing_found(Opts);
                Facts -> render(Facts)
            end
    end.

%% Small models are loose about argument names, so accept the obvious
%% synonyms rather than silently searching for nothing. Same trick
%% sensor_tool:dispatch/1 uses.
opts(Args) ->
    Base = #{limit => limit(first_value(Args, [<<"limit">>, <<"count">>, <<"n">>])),
             keywords => keywords(first_value(Args, [<<"query">>, <<"q">>, <<"search">>,
                                                     <<"text">>, <<"keywords">>, <<"about">>])),
             speaker => speaker(first_value(Args, [<<"speaker">>, <<"source">>, <<"role">>]))},
    add_opt(who, who(first_value(Args, [<<"who">>, <<"person">>, <<"subject">>])),
            add_opt(since, since(first_value(Args, [<<"since">>, <<"from">>, <<"after">>])),
                    Base)).

add_opt(_Key, undefined, Opts) -> Opts;
add_opt(Key, Value, Opts) -> Opts#{Key => Value}.

limit(undefined) -> ?DEFAULT_LIMIT;
limit(N) when is_integer(N), N > 0 -> min(N, ?MAX_LIMIT);
limit(B) when is_binary(B) ->
    try limit(binary_to_integer(B)) catch _:_ -> ?DEFAULT_LIMIT end;
limit(_) -> ?DEFAULT_LIMIT.

keywords(undefined) -> [];
keywords(B) when is_binary(B) ->
    Lower = iolist_to_binary(string:lowercase(B)),
    Words = [string:trim(W) || W <- binary:split(Lower, [<<" ">>, <<",">>], [global])],
    %% Drop the filler the model tends to echo back into `query'; leaving it in
    %% ANDs the search down to nothing.
    [W || W <- Words, W =/= <<>>, byte_size(W) >= 3,
          not fact_dict:is(stopwords, W)];
keywords(L) when is_list(L) ->
    lists:flatmap(fun(X) -> keywords(to_bin(X)) end, L);
keywords(_) -> [].

%% Default to what the *user* said. Bot replies are stored too, but they are
%% the model's own assertions -- surfacing them by default would let a
%% confident hallucination come back later looking like a remembered fact.
speaker(undefined) -> user;
speaker(<<"any">>) -> any;
speaker(<<"all">>) -> any;
speaker(<<"bot">>) -> bot;
speaker(<<"assistant">>) -> bot;
speaker(<<"inky">>) -> bot;
speaker(<<"user">>) -> user;
speaker(<<"me">>) -> user;
speaker(B) when is_binary(B) -> user;
speaker(_) -> user.

who(undefined) -> undefined;
who(B) when is_binary(B), B =/= <<>> -> B;
who(_) -> undefined.

%% "7d", "24h", "3w", "6m", "1y". Anything unparseable means all time, which
%% is the safer failure -- a bad `since' silently hiding every fact would look
%% exactly like an empty store.
since(undefined) -> undefined;
since(B) when is_binary(B) ->
    case re:run(string:lowercase(B), "^(\\d+)\\s*([hdwmy])", [{capture, all_but_first, binary}]) of
        {match, [N, Unit]} ->
            erlang:system_time(second) - binary_to_integer(N) * unit(Unit);
        _ ->
            undefined
    end;
since(_) -> undefined.

unit(<<"h">>) -> 3600;
unit(<<"d">>) -> 86400;
unit(<<"w">>) -> 7 * 86400;
unit(<<"m">>) -> 30 * 86400;
unit(<<"y">>) -> 365 * 86400.

first_value(Args, Keys) ->
    case [V || K <- Keys, V <- [maps:get(K, Args, undefined)], V =/= undefined] of
        [V | _] -> V;
        [] -> undefined
    end.

to_bin(B) when is_binary(B) -> B;
to_bin(L) when is_list(L) -> iolist_to_binary(L);
to_bin(_) -> <<>>.

%%--------------------------------------------------------------------
%% Rendering
%%--------------------------------------------------------------------

%% Never return an empty binary: ollama_worker feeds this straight back to the
%% model, and an empty tool result reads as a failed call.
nothing_found(Opts) ->
    Where = case maps:get(keywords, Opts, []) of
                [] -> <<"in the fact store">>;
                Ks -> <<"about ", (iolist_to_binary(lists:join(<<" ">>, Ks)))/binary>>
            end,
    <<"Nothing recorded ", Where/binary, ".">>.

render(Facts) ->
    Lines = [line(F) || F <- Facts],
    Header = iolist_to_binary(io_lib:format("~p recorded fact(s), newest first:",
                                            [length(Facts)])),
    iolist_to_binary(lists:join(<<"\n">>, [Header | Lines])).

line(#fact{} = F) ->
    Slots = [{<<"who">>, F#fact.who},
             {<<"what">>, F#fact.what},
             {<<"when">>, when_text(F)},
             {<<"where">>, F#fact.where},
             {<<"how">>, F#fact.how},
             {<<"why">>, F#fact.why}],
    Filled = [<<K/binary, "=\"", V/binary, "\"">> || {K, V} <- Slots, V =/= undefined],
    Body = case Filled of
               [] -> F#fact.text;
               _ -> iolist_to_binary(lists:join(<<" ">>, Filled))
           end,
    <<(fact_time:format(F#fact.said_at))/binary, " [",
      (atom_to_binary(F#fact.speaker))/binary, "] ", Body/binary>>.

%% Show the resolved date next to the phrase when we have one -- "next
%% tuesday" is meaningless to the model without knowing which tuesday.
when_text(#fact{when_text = undefined}) ->
    undefined;
when_text(#fact{when_text = Text, when_at = undefined}) ->
    Text;
when_text(#fact{when_text = Text, when_at = At}) ->
    <<Text/binary, " (", (fact_time:format(At))/binary, ")">>.
