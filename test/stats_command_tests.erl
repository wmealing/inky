-module(stats_command_tests).

-include_lib("eunit/include/eunit.hrl").

report_test() ->
    Host = <<"uptime  8d 0h 44m\nmemory  8.2G / 29.0G used (28%)">>,
    Crashes = <<"0 crashes and 0 sensor read failures in the last 2 days.">>,
    ?assertEqual(<<"host\n", Host/binary, "\n\n"
                   "processes\n2 up\n\n"
                   "crashes\n", Crashes/binary>>,
                 stats_report:report({ok, Host}, [{<<"inky">>, up, <<>>}, {<<"speech">>, up, <<>>}],
                                     Crashes)).

%% /stats takes nothing after the name.
handle_test() ->
    ?assertEqual(pass, stats_command:handle(<<"/stats host">>, #{})),
    ?assertEqual(pass, stats_command:handle(<<"/statsx">>, #{})).

not_up_test() ->
    R = stats_report:report({error, <<"not_running">>},
                            [{<<"inky">>, up, <<>>},
                             {<<"track_bt">>, failing, <<"fail 3">>},
                             {<<"cast_sensor">>, busy, <<>>}],
                            <<"none">>),
    ?assertMatch({match, _}, re:run(R, <<"^host\nunavailable \\(not_running\\)\n">>)),
    ?assertMatch({match, _},
                 re:run(R, <<"\nprocesses\n1 up; not: track_bt \\(fail 3\\), cast_sensor \\(busy\\)\n">>)).
