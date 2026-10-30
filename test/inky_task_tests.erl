-module(inky_task_tests).

-include_lib("eunit/include/eunit.hrl").

value_test() ->
    ?assertEqual({ok, 3}, inky_task:run(fun() -> 1 + 2 end, 1000)).

crash_is_an_error_not_a_crash_test() ->
    ?assertMatch({error, {crashed, {error, badarith, _}}},
                 inky_task:run(fun() -> 1 / zero() end, 1000)),
    ?assertMatch({error, {crashed, {throw, oops, _}}}, inky_task:run(fun() -> throw(oops) end, 1000)),
    ?assertMatch({error, {crashed, {exit, gone, _}}}, inky_task:run(fun() -> exit(gone) end, 1000)).

hang_times_out_and_is_killed_test() ->
    Self = self(),
    ?assertEqual({error, timeout},
                 inky_task:run(fun() -> Self ! {worker, self()}, timer:sleep(infinity) end, 50)),
    receive {worker, Pid} -> ?assertNot(is_process_alive(Pid)) end.

leaves_nothing_in_the_mailbox_test() ->
    inky_task:run(fun() -> ok end, 1000),
    inky_task:run(fun() -> timer:sleep(infinity) end, 10),
    ?assertEqual({messages, []}, erlang:process_info(self(), messages)).

zero() -> 0.
