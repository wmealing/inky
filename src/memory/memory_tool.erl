-module(memory_tool).

%% Lets the model search what the user asked to be remembered (memory_store),
%% for questions the memory route doesn't take: "when did I service the
%% pump?". interpret/0 is true: the model answers from the entries rather
%% than showing them. Private ones (memory_store:private/1) are only counted,
%% so the model can send the user to the memory route for them.

-behaviour(inky_tool).

-export([name/0, schema/0, matches/1, interpret/0, dispatch/1]).

name() ->
    <<"recall_memory">>.

interpret() ->
    true.

%% Words that point back at something said before, or a question that shares
%% words with a saved memory ("what is the door code?").
matches(Content) ->
    inky_tool:mentions(Content, [<<"remember">>, <<"recall">>, <<"memory">>, <<"memories">>,
                                 <<"forgot">>, <<"did i say">>, <<"did i tell">>,
                                 <<"what did i">>, <<"when did i">>, <<"where did i">>,
                                 <<"last time">>, <<"again?">>])
        orelse memory:notes(Content) =/= [].

schema() ->
    inky_tool:function(
      name(),
      <<"Search the notes the user asked you to remember (\"remember that ...\"). "
        "Use it when the user asks about something they told you to keep, or something "
        "said before that isn't in this conversation. Returns the matching notes with "
        "the date each was saved.">>,
      #{query => {string, <<"Words to search for, e.g. \"pump\" or \"gate code\".">>}},
      [query]).

dispatch(Args) ->
    Query = query(Args),
    {Private, Open} = lists:partition(fun memory_store:private/1, memory_store:search(Query)),
    Lines = [io_lib:format("~ts (saved ~ts)", [T, date(At)]) || #{text := T, at := At} <- Open],
    Held = [io_lib:format("~ts also match~ts. They are not shown to you; the user can see "
                          "them by asking \"what do you remember about ~ts\".",
                          [case length(Private) of 1 -> "1 private memory"; N -> [integer_to_list(N), " private memories"] end,
                           case length(Private) of 1 -> "es"; _ -> "" end, Query]) || Private =/= []],
    case Lines ++ Held of
        [] -> iolist_to_binary(["Nothing remembered matches \"", Query, "\". The user can save "
                                "something with \"remember that ...\"."]);
        All -> iolist_to_binary(lists:join("\n", All))
    end.

%% Small models are loose about argument names.
query(Args) ->
    case [V || K <- [<<"query">>, <<"q">>, <<"search">>, <<"text">>, <<"about">>],
               V <- [maps:get(K, Args, undefined)], is_binary(V)] of
        [Q | _] -> Q;
        [] -> <<>>
    end.

date(At) ->
    {{Y, Mo, D}, _} = calendar:system_time_to_local_time(At, second),
    io_lib:format("~4..0b-~2..0b-~2..0b", [Y, Mo, D]).
