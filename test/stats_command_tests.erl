-module(stats_command_tests).

-include_lib("eunit/include/eunit.hrl").

is_command_test_() ->
    C = fun stats_report:is_command/1,
    [?_assert(C(<<"/stats">>)),
     ?_assert(C(<<" /Stats@inky_bot ">>)),
     ?_assert(C(<<"/stat">>)),
     ?_assertNot(C(<<"/stats host">>)),
     ?_assertNot(C(<<"/statsx">>)),
     ?_assertNot(C(<<"/stats@">>)),
     ?_assertNot(C(<<"stats">>))].

report_test() ->
    Host = <<"uptime  8d 0h 44m\nmemory  8.2G / 29.0G used (28%)">>,
    Crashes = <<"0 crashes and 0 sensor read failures in the last 2 days.">>,
    ?assertEqual(<<"host\n", Host/binary, "\n\n"
                   "processes\n2 up\n\n"
                   "crashes\n", Crashes/binary>>,
                 stats_report:report({ok, Host}, [{<<"inky">>, up, <<>>}, {<<"speech">>, up, <<>>}],
                                     Crashes)).

not_up_test() ->
    R = stats_report:report({error, <<"not_running">>},
                            [{<<"inky">>, up, <<>>},
                             {<<"track_bt">>, failing, <<"fail 3">>},
                             {<<"cast_sensor">>, busy, <<>>}],
                            <<"none">>),
    ?assertMatch({match, _}, re:run(R, <<"^host\nunavailable \\(not_running\\)\n">>)),
    ?assertMatch({match, _},
                 re:run(R, <<"\nprocesses\n1 up; not: track_bt \\(fail 3\\), cast_sensor \\(busy\\)\n">>)).
