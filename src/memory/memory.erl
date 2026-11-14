-module(memory).

%% Memory over chat, answered in inky:route/3 before the model (it writes
%% state, and a small model would say "I'll remember that" and keep nothing):
%%
%%   remember that the pump was serviced in March     /remember ...
%%   memories / what do you remember                  everything, numbered
%%   what do you remember about the pump              /recall pump, do you remember ...
%%   forget memory 3 / forget the memory about the pump
%%   remember privately that the alarm is 1234
%%
%% What is stored is exactly what was said after "remember (that)". A
%% "remember ...?" is a question, so it searches instead. memory_store keeps
%% them.
%%
%% Questions that don't say "remember" ("what is the door code?") go to the
%% model, and notes/1 is how they reach it: ollama_worker puts the best
%% matches beside the question, so the answer doesn't depend on the model
%% choosing to call memory_tool (qwen skips tool calls).
%%
%% A private memory (memory_store:private/1: a password, code, PIN..., or saved
%% "privately") never goes to the model that way. A question all of whose words
%% are in one ("what is the door code?") is answered here instead, from the
%% store, so it still works; any other question gets no private notes.

-export([handle/2, notes/1]).
%% Pure, for tests.
-export([command/1]).

-define(NOTES_MAX, 3).

%% A reply that shows a private memory, or a message that saves one, is
%% {reply_private, _}: inky sends it but logs neither side (conversation_log
%% is plain files).
-spec handle(binary(), #{user := binary(), atom() => term()}) ->
          {reply | reply_private, binary()} | pass.
handle(Text, #{user := User}) ->
    case command(Text) of
        {remember, What} ->
            Saved = memory_store:add(User, What),
            reply(remembered(Saved), [M || {_, M} <- [Saved], is_map(M)] ++ [#{text => What}]);
        {remember_private, What} ->
            {reply_private, remembered(memory_store:add(User, What, true))};
        list ->
            Ms = memory_store:list(),
            reply(list_text(Ms), Ms);
        {recall, About} ->
            Ms = memory_store:search(About),
            reply(recall_text(About, Ms), Ms);
        {forget, Which} ->
            Result = memory_store:forget(Which),
            reply(forget_text(Which, Result), case Result of
                                                  {ok, M} -> [M];
                                                  {ambiguous, Ms} -> Ms;
                                                  not_found -> []
                                              end);
        pass ->
            private_answer(Text)
    end.

%% Private if any of the memories it shows (or saves) is.
reply(Text, Ms) ->
    case lists:any(fun memory_store:private/1, Ms) of
        true -> {reply_private, Text};
        false -> {reply, Text}
    end.

-spec command(binary()) -> {remember | remember_private, binary()} | list | {recall, binary()}
                           | {forget, pos_integer() | binary()} | pass.
command(Text) ->
    T = string:trim(Text),
    first(T, [{"^(?:forget|delete|remove)(?: the)? memory (?:number |no\\.? |#)?(\\d+)\\.?$",
               fun([N]) -> {forget, binary_to_integer(N)} end},
              {"^(?:forget|delete|remove)(?: the)? memory (?:about |of )?(.+?)\\.?$",
               fun([W]) -> {forget, W} end},
              {"^(?:/memories|memories|what do you remember|(?:show|list)(?: all)?(?: my| your| the)?"
               " memories)\\??$",
               fun(_) -> list end},
              {"^(?:/recall|what do you remember about|do you remember|remember when"
               "|what did i (?:say|tell you) about)\\s+(.+?)\\s*\\??$",
               fun([A]) -> {recall, A} end},
              {"^(?:/remember|(?:please )?remember)\\s+(?:privately|secretly|in private)(?: that)?"
               "[:,]?\\s+(.+?)[.!]*$",
               fun([W]) -> {remember_private, W} end},
              {"^(?:/remember|(?:please )?remember)(?: that)?[:,]?\\s+(.+?)\\s*\\?$",
               fun([A]) -> {recall, A} end},
              {"^(?:/remember|(?:please )?remember)(?: that)?[:,]?\\s+(.+?)[.!]*$",
               fun([W]) -> {remember, W} end}]).

first(_T, []) -> pass;
first(T, [{Re, Then} | Rest]) ->
    case re:run(T, Re, [caseless, unicode, {capture, all_but_first, binary}]) of
        {match, Groups} -> Then(Groups);
        match -> Then([]);
        nomatch -> first(T, Rest)
    end.

remembered({ok, M}) ->
    iolist_to_binary(["Remembered ", tag(M), ": ", maps:get(text, M),
                      [["\nPrivate: it won't be shown to the model; ask me \"what do you "
                        "remember about ...\" to see it."] || memory_store:private(M)]]);
remembered({already, M}) ->
    iolist_to_binary(["Already remembered ", tag(M), ": ", maps:get(text, M)]);
remembered({error, Reason}) ->
    iolist_to_binary(io_lib:format("Couldn't save that: ~p", [Reason])).

list_text([]) ->
    <<"Nothing remembered yet. Say \"remember that ...\" to keep something.">>;
list_text(Ms) ->
    iolist_to_binary(["Remembered:\n", lists:join("\n", [line(M) || M <- Ms])]).

recall_text(About, []) ->
    iolist_to_binary(["I don't remember anything about ", About, "."]);
recall_text(_About, Ms) ->
    iolist_to_binary(lists:join("\n", [line(M) || M <- Ms])).

forget_text(_, {ok, M}) ->
    iolist_to_binary(["Forgot ", line(M)]);
forget_text(N, not_found) when is_integer(N) ->
    iolist_to_binary(["There's no memory #", integer_to_list(N), " (\"memories\" lists them)."]);
forget_text(Words, not_found) ->
    iolist_to_binary(["No memory mentions ", Words, "."]);
forget_text(_, {ambiguous, Ms}) ->
    iolist_to_binary(["More than one matches; say \"forget memory <number>\":\n",
                      lists:join("\n", [line(M) || M <- Ms])]).

%% The memories that may answer Text, as lines for the model: "the bins go out
%% Tuesday night (saved 7 Nov)". Private ones never. Never fails the caller: no
%% store means no notes.
-spec notes(binary()) -> [binary()].
notes(Text) ->
    try memory_store:search(Text) of
        Ms -> [iolist_to_binary([T, " (saved ", day(At), ")"])
               || #{text := T, at := At} <- lists:sublist([M || M <- Ms, not memory_store:private(M)],
                                                          ?NOTES_MAX)]
    catch exit:_ -> []
    end.

%% A question every word of which is in one private memory ("what is the door
%% code?"), answered from the store so the model never sees it. Anything else
%% passes on.
private_answer(Text) ->
    Question = re:run(Text, "\\?\\s*$|^\\s*(?:what|where|when|which|who|how|tell me)\\b",
                      [caseless, unicode]) =/= nomatch,
    Want = memory_store:words(Text),
    try [M || Question, Want =/= [], M <- memory_store:list(), memory_store:private(M),
              Want -- memory_store:words(maps:get(text, M)) =:= []] of
        [] -> pass;
        Ms -> {reply_private, iolist_to_binary(["From memory:\n",
                                                 lists:join("\n", [line(M) || M <- Ms])])}
    catch exit:_ -> pass
    end.

%% "#3 (2 Nov): the pump was serviced in March", "#6 (7 Nov, private): ..."
line(#{id := Id, text := What, at := At} = M) ->
    ["#", integer_to_list(Id), " (", day(At), [", private" || memory_store:private(M)], "): ", What].

tag(#{id := Id} = M) ->
    ["(#", integer_to_list(Id), [", private" || memory_store:private(M)], ")"].

day(At) ->
    {{_, Mo, D}, _} = calendar:system_time_to_local_time(At, second),
    [integer_to_list(D), " ", element(Mo, {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                           "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"})].
