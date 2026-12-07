-module(samsung_tests).

%% SmartThings JSON shapes, cycle-finish detection, the sensor's text, and
%% choosing which machine a command is for. No network.

-include_lib("eunit/include/eunit.hrl").

devices_json() ->
    json:decode(<<"{\"items\": [
      {\"deviceId\": \"d1\", \"label\": \"Dryer\", \"name\": \"[dryer] Samsung\",
       \"components\": [{\"id\": \"main\", \"capabilities\": [
          {\"id\": \"switch\"}, {\"id\": \"dryerOperatingState\"}, {\"id\": \"remoteControlStatus\"}]}]},
      {\"deviceId\": \"w1\", \"label\": \"\", \"name\": \"Washer\",
       \"components\": [{\"id\": \"main\", \"capabilities\": [{\"id\": \"samsungce.washerOperatingState\"}]}]},
      {\"deviceId\": \"tv\", \"label\": \"Lounge TV\",
       \"components\": [{\"id\": \"main\", \"capabilities\": [{\"id\": \"switch\"}]}]}]}">>).

status_json() ->
    json:decode(<<"{\"components\": {\"main\": {
      \"dryerOperatingState\": {\"machineState\": {\"value\": \"run\"},
                                \"dryerJobState\": {\"value\": \"drying\"},
                                \"completionTime\": {\"value\": \"2026-10-25T05:00:00.000Z\"}},
      \"remoteControlStatus\": {\"remoteControlEnabled\": {\"value\": \"true\"}},
      \"switch\": {\"switch\": {\"value\": \"on\"}}}}}">>).

parse_devices_test() ->
    [D, W, T] = smartthings:parse_devices(devices_json()),
    ?assertMatch(#{id := <<"d1">>, label := <<"Dryer">>, kind := dryer}, D),
    %% An empty label falls back to the name.
    ?assertMatch(#{id := <<"w1">>, label := <<"Washer">>, kind := washer}, W),
    ?assertMatch(#{kind := other}, T),
    ?assertEqual([], smartthings:parse_devices(#{})).

parse_status_test() ->
    ?assertEqual(#{machine_state => <<"run">>, job_state => <<"drying">>,
                   completion_time => <<"2026-10-25T05:00:00.000Z">>,
                   remote_control => <<"true">>, switch => <<"on">>},
                 smartthings:parse_status(status_json())),
    ?assertMatch(#{machine_state := undefined, job_state := undefined},
                 smartthings:parse_status(#{<<"components">> => #{<<"main">> => #{}}})).

finished_test_() ->
    [?_assert(samsung_sensor:finished(<<"run">>, <<"stop">>, false)),
     %% Stays finished until it runs again; a pause or a first sight isn't one.
     ?_assert(samsung_sensor:finished(<<"stop">>, <<"stop">>, true)),
     ?_assertNot(samsung_sensor:finished(<<"stop">>, <<"run">>, true)),
     ?_assertNot(samsung_sensor:finished(<<"run">>, <<"pause">>, false)),
     ?_assertNot(samsung_sensor:finished(undefined, <<"stop">>, false))].

started_test_() ->
    [?_assert(samsung_sensor:started(<<"stop">>, <<"run">>, false)),
     ?_assert(samsung_sensor:started(<<"pause">>, <<"run">>, false)),
     %% Stays started until it stops; and a machine already running when inky
     %% first sees it (no prior sample) isn't announced.
     ?_assert(samsung_sensor:started(<<"run">>, <<"run">>, true)),
     ?_assertNot(samsung_sensor:started(undefined, <<"run">>, false)),
     ?_assertNot(samsung_sensor:started(<<"run">>, <<"stop">>, true))].

alerts_test() ->
    R = #{devices => [#{id => <<"d1">>, label => <<"Dryer">>,
                        started => false, finished => true},
                      #{id => <<"w1">>, label => <<"Washer">>,
                        started => true, finished => false}]},
    ?assertEqual([{{started, <<"w1">>}, <<"Washer has started.">>},
                  {{finished, <<"d1">>}, <<"Dryer has finished.">>}],
                 samsung_sensor:alerts(R, x)),
    ?assertEqual(silent, samsung_sensor:resolved({started, <<"w1">>})),
    ?assertEqual(silent, samsung_sensor:resolved({finished, <<"d1">>})).

%% A failed read between polls keeps a finished cycle's alert active, so it
%% isn't announced again when the reads work again.
failed_read_keeps_alerts_test() ->
    D = #{id => <<"d1">>, label => <<"Dryer">>, kind => dryer},
    Poll = fun(Result, S) ->
                   {R, S1} = samsung_sensor:observe({D, Result}, S),
                   {samsung_sensor:alerts(#{devices => [R]}, x), S1}
           end,
    Finished = [{{finished, <<"d1">>}, <<"Dryer has finished.">>}],
    {ok, S0} = samsung_sensor:init(),
    {[], S1} = Poll({ok, #{machine_state => <<"run">>}}, S0),
    {Finished, S2} = Poll({ok, #{machine_state => <<"stop">>}}, S1),
    {Finished, S3} = Poll({error, timeout}, S2),
    ?assertMatch({Finished, _}, Poll({ok, #{machine_state => <<"stop">>}}, S3)).

device_line_test_() ->
    Status = smartthings:parse_status(status_json()),
    Now = calendar:rfc3339_to_system_time("2026-10-25T04:37:00Z", [{unit, second}]),
    Line = iolist_to_binary(samsung_sensor:device_line(
                              #{label => <<"Dryer">>, kind => dryer, status => Status}, Now)),
    [?_assertMatch(<<"Dryer (dryer): running, drying, done about ", _/binary>>, Line),
     ?_assertMatch({_, _}, binary:match(Line, <<"(23m left), remote control on">>)),
     ?_assertEqual(<<"Washer (washer): stopped">>,
                   iolist_to_binary(samsung_sensor:device_line(
                                      #{label => <<"Washer">>, kind => washer,
                                        status => #{machine_state => <<"stop">>,
                                                    job_state => <<"none">>}}, Now))),
     ?_assertMatch(<<"Dryer: couldn't read status (SmartThings token rejected", _/binary>>,
                   iolist_to_binary(samsung_sensor:device_line(
                                      #{label => <<"Dryer">>, error => token_rejected}, Now))),
     ?_assertMatch(<<"SmartThings isn't set up", _/binary>>,
                   samsung_sensor:format(#{configured => false}))].

pick_test_() ->
    Dryer = #{id => <<"d1">>, label => <<"Laundry Dryer">>, kind => dryer},
    Washer = #{id => <<"w1">>, label => <<"Bosch-ish Washer">>, kind => washer},
    [?_assertEqual({ok, Dryer}, samsung_controller:pick([Dryer], <<>>)),
     ?_assertEqual({ok, Dryer}, samsung_controller:pick([Dryer, Washer], <<"Dryer">>)),
     ?_assertEqual({ok, Washer}, samsung_controller:pick([Dryer, Washer], <<"bosch">>)),
     ?_assertMatch({error, <<"Which one? There is: Laundry Dryer, Bosch-ish Washer.">>},
                   samsung_controller:pick([Dryer, Washer], <<>>)),
     ?_assertMatch({error, <<"I don't know which machine", _/binary>>},
                   samsung_controller:pick([Dryer, Washer], <<"oven">>)),
     ?_assertMatch({error, <<"No Samsung", _/binary>>}, samsung_controller:pick([], <<>>))].

controller_test_() ->
    [?_assert(samsung_controller:matches(<<"start the dryer">>)),
     ?_assertNot(samsung_controller:matches(<<"is the dryer done?">>)),
     ?_assert(samsung_controller:needs_confirm(<<"start">>, #{})),
     ?_assertNot(samsung_controller:needs_confirm(<<"pause">>, #{})),
     ?_assertEqual(<<"start dryer">>, samsung_controller:describe(<<"start">>, #{<<"device">> => <<"dryer">>})),
     ?_assertEqual(<<"run">>, samsung_controller:machine_arg(<<"start">>)),
     %% Several actions: each offered as Name_Action.
     ?_assertEqual(<<"appliance_stop">>, inky_controllers:function_name(samsung_controller, <<"stop">>))].

not_configured_test() ->
    application:unset_env(inky, smartthings),
    {ok, R, _} = samsung_sensor:read(element(2, samsung_sensor:init())),
    ?assertEqual(#{configured => false}, R),
    ?assertEqual(<<"SmartThings isn't set up, so I can't reach the machines.">>,
                 samsung_controller:act(<<"stop">>, #{})).
