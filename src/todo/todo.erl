-module(todo).

%% The todo queue over chat, answered in inky:route/3 before the model (it
%% writes state, and starts a run):
%%
%%   todo: update /help to show all device control    adds a "- [ ] ..." line
%%   /todo <text>, add a todo <text>
%%   /todo, todos, todo list, what's on my todo list  what's waiting
%%   /todo run, todo run, run the todos               works through them
%%   todo 3, /todo show 3, show todo 3                 one item, by its number
%%   todo edit 3 <text>, change todo 3 to <text>       rewrites an item
%%   todo delete 3, /todo rm 3, remove todo 3          drops an item
%%
%% Numbers are the list's: the Nth item still waiting. Editing or deleting
%% is refused while a run is going, because process-todo.sh drops the top
%% line once it has done it, and would then drop the wrong one.
%%
%% The queue is ~/inky-work/todo.md (the `todo' setting `file'), which
%% todo/process-todo.sh works through with Claude Code; todo_runner runs it
%% and messages the outcome when it finishes.

-export([handle/2, queue_file/0, waiting/1]).
%% Pure, for tests.
-export([parse/1, line/1, append/2, change/3]).

-define(DEFAULT_FILE, "~/inky-work/todo.md").
-define(MAX_ITEM, 500).

-spec handle(binary(), map()) -> {reply, binary()} | pass.
handle(Text, _Ctx) ->
    case parse(Text) of
        {add, Item} -> {reply, add(Item)};
        list -> {reply, list_text(waiting(read()))};
        run -> {reply, run()};
        {show, N} -> {reply, show(N)};
        {delete, N} -> {reply, if_idle(fun() -> delete(N) end)};
        {edit, N, Item} -> {reply, if_idle(fun() -> edit(N, Item) end)};
        {edit_how, N} ->
            {reply, iolist_to_binary(["To change todo ", integer_to_list(N), ", say \"todo edit ",
                                      integer_to_list(N), " <the new text>\"."])};
        pass -> pass
    end.

-define(PREFIX, "(?:/todos?(?:@\\S+)?|todos?)").
-define(NUM, "(?:#|number |no\\.? ?)?(\\d+)").
-define(TO, "(?:\\s*:\\s*|\\s+to\\s+|\\s+with\\s+").

%% Run, list and the numbered commands are checked before add, so "todo
%% run" or "todo delete 3" is never added as an item. The numbered ones need
%% a number, so "todo: delete the old logs" is still an item.
-spec parse(binary()) -> {add, binary()} | list | run | {show, pos_integer()}
                         | {delete, pos_integer()} | {edit, pos_integer(), binary()}
                         | {edit_how, pos_integer()} | pass.
parse(Text) ->
    T = string:trim(Text),
    L = string:trim(T, trailing, ".!?"),
    %% Anything that only says "go" is a run, never an item "run now"; a
    %% task after it ("todo run the tests") is still an item.
    Run = "^" ?PREFIX "(?:\\s*:\\s*|\\s+-\\s+|\\s+)(?:run|start|go|process)"
          "(?:\\s+(?:them|it|all|everything|the list|the queue|the todos?|now|please))*$"
          "|^(?:run|process|do|start|work through)(?: all| all the| the| my)? todos?"
          "(?: list| queue)?(?:\\s+(?:now|please))*$",
    List = "^" ?PREFIX "(?:\\s+list)?$"
           "|^(?:list|show)(?: me)?(?: the| my)? todos?(?: list)?$"
           "|^what(?:'s| is| are)(?: on)?(?: the| my)? todos?(?: list)?$",
    Show = ["^" ?PREFIX "\\s+(?:show\\s+|read\\s+)?" ?NUM "$",
            "^(?:show|read|what(?:'s| is))(?: me)?(?: the)? todo " ?NUM "$"],
    Delete = ["^" ?PREFIX "\\s+(?:delete|remove|rm|del|drop|cancel)\\s+" ?NUM "$",
              "^(?:delete|remove|drop|cancel)(?: the)? todo " ?NUM "$"],
    %% "update" and "change" right after "todo" need "to" or ":" ("todo
    %% update 2 packages" is an item); "edit" doesn't.
    Edit = ["^" ?PREFIX "\\s+edit\\s+" ?NUM ?TO "|\\s+-\\s+|\\s+)(.+)$",
            "^" ?PREFIX "\\s+(?:change|update|replace)\\s+" ?NUM ?TO ")(.+)$",
            "^(?:edit|change|update|replace)(?: the)? todo " ?NUM ?TO ")(.+)$"],
    %% An edit with nothing to change it to: not an item "edit 2".
    EditHow = ["^" ?PREFIX "\\s+(?:edit|change|update|replace)\\s+" ?NUM "$",
               "^(?:edit|change|update|replace)(?: the)? todo " ?NUM "$"],
    Add = "^(?:/todo(?:@\\S+)?|todo|add (?:a |another )?todo(?: item)?|new todo)"
          "(?:\\s*:\\s*|\\s+-\\s+|\\s+)(.+)$",
    case {matches(L, [Run]), matches(L, [List]), matches(L, Show), matches(L, Delete),
          matches(T, Edit), matches(L, EditHow), matches(T, [Add])} of
        {{match, _}, _, _, _, _, _, _} -> run;
        {_, {match, _}, _, _, _, _, _} -> list;
        {_, _, {match, [N]}, _, _, _, _} -> number(show, N);
        {_, _, _, {match, [N]}, _, _, _} -> number(delete, N);
        {_, _, _, _, {match, [N, Item]}, _, _} ->
            case {number(edit, N), item(Item)} of
                {{edit, I}, {add, New}} -> {edit, I, New};
                _ -> pass
            end;
        %% A todo typed over several lines is joined into one by item/1.
        {_, _, _, _, _, {match, [N]}, _} -> number(edit_how, N);
        {_, _, _, _, _, _, {match, [Item]}} -> item(Item);
        _ -> pass
    end.

%% The first of Res that matches, with its captures. dotall: an item may
%% span lines.
matches(S, Res) ->
    Opts = [caseless, unicode, dotall, {capture, all_but_first, binary}],
    case [M || Re <- Res, {match, _} = M <- [re:run(S, Re, Opts)]] of
        [M | _] -> M;
        [] -> nomatch
    end.

number(Tag, N) ->
    case binary_to_integer(N) of
        0 -> pass;
        I -> {Tag, I}
    end.

%% One line, trimmed, of a sane length; nothing left means no item.
item(Raw) ->
    Item = string:trim(re:replace(Raw, "\\s*[\\r\\n]+\\s*", " ", [global, unicode, {return, binary}])),
    case Item of
        <<>> -> pass;
        _ -> {add, string:slice(Item, 0, ?MAX_ITEM)}
    end.

%% The queue's line for an item: a "- [ ] " task, unless it already is one.
-spec line(binary()) -> binary().
line(<<"- [", _/binary>> = Item) -> Item;
line(Item) -> <<"- [ ] ", Item/binary>>.

%% The file's new contents with the item added, keeping it newline-ended.
-spec append(binary(), binary()) -> binary().
append(<<>>, Item) -> <<(line(Item))/binary, "\n">>;
append(Old, Item) ->
    Sep = case binary:last(Old) of
              $\n -> <<>>;
              _ -> <<"\n">>
          end,
    <<Old/binary, Sep/binary, (line(Item))/binary, "\n">>.

%% The items still to do: not blank, not ticked.
-spec waiting(binary()) -> [binary()].
waiting(Contents) ->
    [L || L0 <- binary:split(Contents, <<"\n">>, [global]),
          L <- [string:trim(L0)], is_waiting(L)].

is_waiting(L) ->
    L =/= <<>> andalso re:run(L, "^- \\[[xX]\\]") =:= nomatch.

%% The file with waiting item N (as listed, from 1) replaced by Item's
%% line, or removed with `delete'. {ok, New, OldItem} | {error, {no_item, Count}}.
-spec change(binary(), pos_integer(), binary() | delete) ->
          {ok, binary(), binary()} | {error, {no_item, non_neg_integer()}}.
change(Contents, N, With) ->
    Lines = binary:split(Contents, <<"\n">>, [global]),
    case change(Lines, N, With, []) of
        {ok, New, Old} -> {ok, iolist_to_binary(lists:join(<<"\n">>, New)), Old};
        error -> {error, {no_item, length(waiting(Contents))}}
    end.

change([], _N, _With, _Acc) ->
    error;
change([L | Rest], N, With, Acc) ->
    case {is_waiting(string:trim(L)), N} of
        {true, 1} ->
            Kept = case With of
                       delete -> [];
                       Item -> [line(Item)]
                   end,
            {ok, lists:reverse(Acc, Kept ++ Rest), string:trim(L)};
        {true, _} -> change(Rest, N - 1, With, [L | Acc]);
        {false, _} -> change(Rest, N, With, [L | Acc])
    end.

-spec queue_file() -> string().
queue_file() ->
    inky_files:expand(unicode:characters_to_list(inky_env:get([todo, file], ?DEFAULT_FILE))).

read() ->
    case file:read_file(queue_file()) of
        {ok, B} -> B;
        {error, _} -> <<>>
    end.

add(Item) ->
    File = queue_file(),
    ok = filelib:ensure_dir(File),
    New = append(read(), Item),
    case file:write_file(File, New) of
        ok ->
            N = length(waiting(New)),
            iolist_to_binary(["Added to the todo list (", integer_to_list(N), " waiting): ", Item,
                              "\nSay \"todo run\" to work through them."]);
        {error, Reason} ->
            iolist_to_binary(io_lib:format("Couldn't write ~ts: ~p", [File, Reason]))
    end.

list_text([]) ->
    <<"No todos waiting. Add one with \"todo: <what to do>\".">>;
list_text(Items) ->
    iolist_to_binary(["Todos waiting:\n",
                      lists:join("\n", [[integer_to_list(I), ". ", strip(L)]
                                        || {I, L} <- lists:zip(lists:seq(1, length(Items)), Items)]),
                      "\n\n\"todo run\" works through them; \"todo edit 2 <text>\" "
                      "or \"todo delete 2\" changes one."]).

strip(<<"- [ ] ", Rest/binary>>) -> Rest;
strip(L) -> L.

show(N) ->
    Items = waiting(read()),
    case N =< length(Items) of
        true ->
            iolist_to_binary(["Todo ", integer_to_list(N), " of ", integer_to_list(length(Items)),
                              ": ", strip(lists:nth(N, Items))]);
        false -> no_item(N, length(Items))
    end.

delete(N) ->
    rewrite(N, delete, fun(Old, Left) ->
                               ["Deleted todo ", integer_to_list(N), ": ", strip(Old),
                                " (", integer_to_list(Left), " waiting)."]
                       end).

edit(N, Item) ->
    rewrite(N, Item, fun(Old, _Left) ->
                             ["Changed todo ", integer_to_list(N), "\nwas: ", strip(Old),
                              "\nnow: ", Item]
                     end).

rewrite(N, With, Reply) ->
    File = queue_file(),
    case change(read(), N, With) of
        {ok, New, Old} ->
            case file:write_file(File, New) of
                ok -> iolist_to_binary(Reply(Old, length(waiting(New))));
                {error, Reason} ->
                    iolist_to_binary(io_lib:format("Couldn't write ~ts: ~p", [File, Reason]))
            end;
        {error, {no_item, Count}} -> no_item(N, Count)
    end.

no_item(_N, 0) ->
    <<"No todos waiting. Add one with \"todo: <what to do>\".">>;
no_item(N, Count) ->
    iolist_to_binary(["There's no todo ", integer_to_list(N), ": the list has ",
                      plural(Count), " (\"todo\" lists them)."]).

%% Changes wait for a run to finish: it drops the top line when it's done
%% with it, and an edit above that would make it drop the wrong one.
if_idle(Fun) ->
    case todo_runner:running() of
        false -> Fun();
        {true, Since} ->
            iolist_to_binary(["A todo run is going (started ",
                              inky_fmt:duration(erlang:system_time(second) - Since),
                              " ago), so the list can't change until it's done; "
                              "I'll message you when it is."])
    end.

run() ->
    case waiting(read()) of
        [] -> <<"No todos waiting, so there's nothing to run.">>;
        Items ->
            case todo_runner:run() of
                ok ->
                    iolist_to_binary(["Working through ", plural(length(Items)),
                                      "; I'll message you when it's done."]);
                {error, {running, Since}} ->
                    iolist_to_binary(["A todo run is already going (started ",
                                      inky_fmt:duration(erlang:system_time(second) - Since),
                                      " ago); I'll message you when it's done."]);
                {error, {no_script, Path}} ->
                    iolist_to_binary(["Can't find ", Path, " (make deploy links it)."]);
                {error, Reason} ->
                    iolist_to_binary(io_lib:format("Couldn't start the todo run: ~p", [Reason]))
            end
    end.

plural(1) -> "1 todo";
plural(N) -> [integer_to_list(N), " todos"].
