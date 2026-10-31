-module(fact_sensor_tests).

-include_lib("eunit/include/eunit.hrl").

stall(Delta) ->
    [K || {K, _} <- fact_sensor:alerts(#{delta => Delta}, undefined), K =:= extraction_stalled].

%% Nine "/hub ..." commands in one interval, all skipped: not a stall
%% (this alerted for real on 31 Oct 2026).
skipped_commands_are_not_a_stall_test() ->
    ?assertEqual([], stall(#{observed => 9, skipped => 9, facts => 0, errors => 0})).

real_stall_test() ->
    ?assertEqual([extraction_stalled], stall(#{observed => 9, skipped => 0, facts => 0, errors => 0})),
    ?assertEqual([extraction_stalled], stall(#{observed => 12, skipped => 3, facts => 0, errors => 0})).

facts_coming_out_test() ->
    ?assertEqual([], stall(#{observed => 9, skipped => 0, facts => 2, errors => 0})).

first_poll_test() ->
    ?assertEqual([], [K || {K, _} <- fact_sensor:alerts(#{delta => undefined}, undefined),
                           K =:= extraction_stalled]).
