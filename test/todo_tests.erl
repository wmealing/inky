-module(todo_tests).

-include_lib("eunit/include/eunit.hrl").

parse_test_() ->
    P = fun todo:parse/1,
    [?_assertEqual({add, <<"update the  /help command to show all device control functionality.">>},
                   P(<<"todo: update the  /help command to show all device control functionality.">>)),
     ?_assertEqual({add, <<"fix the A&B thing">>}, P(<<"Todo:fix the A&B thing">>)),
     ?_assertEqual({add, <<"check the dryer alerts">>}, P(<<"/todo check the dryer alerts">>)),
     ?_assertEqual({add, <<"look at the logs">>}, P(<<"add a todo: look at the logs">>)),
     ?_assertEqual({add, <<"one line now">>}, P(<<"todo - one\nline now">>)),
     ?_assertEqual(run, P(<<"/todo run">>)),
     ?_assertEqual(run, P(<<"todo run">>)),
     ?_assertEqual(run, P(<<"Run the todos!">>)),
     %% Never added as an item "run ...".
     [?_assertEqual(run, P(R)) || R <- [<<"todo: run">>, <<"todo:run">>, <<"todo - run">>,
                                        <<"/todo run now">>, <<"todo run please">>,
                                        <<"/todo run all">>, <<"todo run them">>,
                                        <<"/todo@inkybot run">>, <<"todos run">>,
                                        <<"todo start">>, <<"/todo go">>,
                                        <<"run the todo list">>, <<"run my todos now">>,
                                        <<"start the todos">>, <<"work through the todos">>]],
     ?_assertEqual({add, <<"run the tests on the NUC">>}, P(<<"/todo run the tests on the NUC">>)),
     ?_assertEqual(list, P(<<"/todo">>)),
     ?_assertEqual(list, P(<<"todos">>)),
     ?_assertEqual(list, P(<<"todo list">>)),
     ?_assertEqual(list, P(<<"what's on my todo list?">>)),
     ?_assertEqual({show, 3}, P(<<"todo 3">>)),
     ?_assertEqual({show, 3}, P(<<"/todo show #3">>)),
     ?_assertEqual({show, 2}, P(<<"what's todo 2?">>)),
     ?_assertEqual({delete, 3}, P(<<"todo delete 3">>)),
     ?_assertEqual({delete, 1}, P(<<"/todo rm 1">>)),
     ?_assertEqual({delete, 2}, P(<<"Remove todo number 2.">>)),
     ?_assertEqual({edit, 2, <<"check the dryer alerts.">>}, P(<<"todo edit 2 check the dryer alerts.">>)),
     ?_assertEqual({edit, 2, <<"fix it">>}, P(<<"/todo edit 2: fix it">>)),
     ?_assertEqual({edit, 1, <<"fix it">>}, P(<<"todo change 1 to fix it">>)),
     ?_assertEqual({edit, 4, <<"one line">>}, P(<<"change todo 4 to one\nline">>)),
     ?_assertEqual({edit, 1, <<"X">>}, P(<<"replace todo #1 with X">>)),
     %% Without a number, or "to", they're items.
     ?_assertEqual({add, <<"delete the old logs">>}, P(<<"todo: delete the old logs">>)),
     ?_assertEqual({add, <<"update 2 packages">>}, P(<<"todo update 2 packages">>)),
     ?_assertEqual(pass, P(<<"todo 0">>)),
     ?_assertEqual({edit_how, 2}, P(<<"todo edit 2">>)),
     %% Not todo commands.
     ?_assertEqual(pass, P(<<"todo:">>)),
     ?_assertEqual(pass, P(<<"todos are a pain">>)),
     ?_assertEqual(pass, P(<<"run df -h">>)),
     ?_assertEqual(pass, P(<<"what should I do today?">>))].

append_test_() ->
    [?_assertEqual(<<"- [ ] a\n">>, todo:append(<<>>, <<"a">>)),
     ?_assertEqual(<<"- [ ] a\n- [ ] b\n">>, todo:append(<<"- [ ] a\n">>, <<"b">>)),
     %% A file without a final newline still gets the item on its own line.
     ?_assertEqual(<<"- [ ] a\n- [ ] b\n">>, todo:append(<<"- [ ] a">>, <<"b">>)),
     ?_assertEqual(<<"- [x] done\n">>, todo:append(<<>>, <<"- [x] done">>))].

waiting_test() ->
    ?assertEqual([<<"- [ ] one">>, <<"- [ ] three">>],
                 todo:waiting(<<"- [ ] one\n\n- [x] two\n  - [ ] three  \n- [X] four\n">>)).

change_test_() ->
    F = <<"- [ ] one\n- [x] done\n\n- [ ] two\n- [ ] three\n">>,
    [?_assertEqual({ok, <<"- [ ] one\n- [x] done\n\n- [ ] three\n">>, <<"- [ ] two">>},
                   todo:change(F, 2, delete)),
     ?_assertEqual({ok, <<"- [x] done\n\n- [ ] two\n- [ ] three\n">>, <<"- [ ] one">>},
                   todo:change(F, 1, delete)),
     ?_assertEqual({ok, <<"- [ ] one\n- [x] done\n\n- [ ] two\n- [ ] 3!\n">>, <<"- [ ] three">>},
                   todo:change(F, 3, <<"3!">>)),
     ?_assertEqual({error, {no_item, 3}}, todo:change(F, 4, delete)),
     ?_assertEqual({error, {no_item, 0}}, todo:change(<<>>, 1, delete))].

parse_output_test() ->
    Out = <<"--- 2026-11-06-03-14-27: - [ ] fix the A&B thing\n"
            "    done: /home/bot/inky-work/todo-results/2026-11-06-03-14-27.md (log /x.log)\n"
            "--- 2026-11-06-03-20-01: - [ ] second\n"
            "    FAILED, left at the top of the queue; see /home/bot/inky-work/todo-log/x.log\n">>,
    #{items := [A, B], empty := false} = todo_runner:parse_output(Out),
    ?assertEqual(<<"tidy up">>, maps:get(item, hd(maps:get(items, todo_runner:parse_output(<<"--- t: - [ ] tidy up.\n">>))))),
    ?assertEqual(#{ts => <<"2026-11-06-03-14-27">>, item => <<"fix the A&B thing">>,
                   result => {done, <<"/home/bot/inky-work/todo-results/2026-11-06-03-14-27.md">>}}, A),
    ?assertEqual(failed, maps:get(result, B)),
    ?assertMatch(#{items := [], empty := true}, todo_runner:parse_output(<<"Queue empty.\n">>)),
    ?assertMatch(#{note := <<"Error: queue '/x' not found">>},
                 todo_runner:parse_output(<<"Error: queue '/x' not found\n">>)).

%% The summary reads each result's Status line, and spots a blocked item.
summary_test() ->
    W = string:trim(os:cmd("mktemp -d")),
    R = filename:join(W, "todo-results"),
    ok = filelib:ensure_dir(filename:join(R, "x")),
    ok = file:write_file(filename:join(R, "t1.md"), <<"# x\n- Timestamp: t1\n- Status: Needs a decision\n">>),
    ok = file:write_file(filename:join(R, "t2.md"), <<"# y\n">>),
    ok = file:write_file(filename:join(W, "todo-item-t2.md"), <<"# Task Resumption Context\n">>),
    try
        Run = #{items => [#{ts => <<"t1">>, item => <<"one">>, result => {done, list_to_binary(filename:join(R, "t1.md"))}},
                          #{ts => <<"t2">>, item => <<"two">>, result => {done, list_to_binary(filename:join(R, "t2.md"))}},
                          #{ts => <<"t3">>, item => <<"three">>, result => failed}],
                empty => false, note => undefined},
        T = todo_runner:summary(Run, {exit, 1}, 125),
        ?assertMatch({match, _}, re:run(T, "^Todo run finished \\(")),
        ?assertMatch({match, _}, re:run(T, "\\n- one: Needs a decision \\(")),
        ?assertMatch({match, _}, re:run(T, "\\n- two: blocked, needs you \\(.*todo-item-t2.md\\)")),
        ?assertMatch({match, _}, re:run(T, "\\n- three: FAILED, still queued")),
        ?assertMatch({match, _}, re:run(T, "still queued: \"todo\" lists them\\.$")),
        ?assertMatch({match, _}, re:run(todo_runner:summary(#{items => [], empty => true, note => undefined},
                                                            timeout, 7200), "^Todo run stopped: it ran past"))
    after
        os:cmd("rm -rf " ++ W)
    end.
