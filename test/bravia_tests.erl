-module(bravia_tests).

%% The BRAVIA API's reply shapes, as the KD-49X7500F (API 5.4.0) gives them.

-include_lib("eunit/include/eunit.hrl").

j(Json) -> json:decode(Json).

power_test_() ->
    [?_assertEqual({ok, standby}, bravia:parse_power(j(<<"[{\"status\":\"standby\"}]">>))),
     ?_assertEqual({ok, active}, bravia:parse_power(j(<<"[{\"status\":\"active\"}]">>)))].

volume_test() ->
    R = j(<<"[[{\"target\":\"speaker\",\"volume\":15,\"mute\":false,\"maxVolume\":100,\"minVolume\":0},"
            "{\"target\":\"headphone\",\"volume\":5,\"mute\":true,\"maxVolume\":100,\"minVolume\":0}]]">>),
    ?assertEqual({ok, #{volume => 15, mute => false, max => 100}}, bravia:parse_volume(R)).

inputs_test() ->
    %% Taken from the TV: only HDMI 2 and 3 had something plugged in.
    R = j(<<"[[{\"uri\":\"extInput:hdmi?port=1\",\"title\":\"HDMI 1\",\"connection\":false,\"label\":\"\",\"icon\":\"meta:hdmi\"},"
            "{\"uri\":\"extInput:hdmi?port=2\",\"title\":\"HDMI 2\",\"connection\":true,\"label\":\"\",\"icon\":\"meta:hdmi\"},"
            "{\"uri\":\"extInput:hdmi?port=3\",\"title\":\"HDMI 3/ARC\",\"connection\":true,\"label\":\"Soundbar\",\"icon\":\"meta:hdmi\"},"
            "{\"uri\":\"extInput:widi?port=1\",\"title\":\"Screen mirroring\",\"connection\":true,\"label\":\"\"}]]">>),
    ?assertEqual({ok, [<<"HDMI 2">>, <<"Soundbar">>]}, bravia:parse_inputs(R)).

playing_test_() ->
    Hdmi = j(<<"[{\"uri\":\"extInput:hdmi?port=2\",\"source\":\"extInput:hdmi\",\"title\":\"HDMI 2\"}]">>),
    Tv = j(<<"[{\"uri\":\"tv:dvbt?trip=4112.545.1&srvName=ABC TV\",\"source\":\"tv:dvbt\","
             "\"dispNum\":\"002\",\"title\":\"ABC TV\",\"programTitle\":\"News\"}]">>),
    [?_assertEqual({ok, #{kind => input, title => <<"HDMI 2">>, uri => <<"extInput:hdmi?port=2">>}},
                   bravia:parse_playing(Hdmi)),
     ?_assertMatch({ok, #{kind := broadcast, title := <<"ABC TV">>, channel := <<"002">>,
                          programme := <<"News">>}}, bravia:parse_playing(Tv))].

errors_test_() ->
    [?_assertEqual(needs_key, bravia:error_reason({403, <<"Forbidden">>})),
     ?_assertEqual(display_off, bravia:error_reason({40005, <<"Display Is Turned off">>})),
     ?_assertEqual(app_open, bravia:error_reason({7, <<"Illegal State">>})),
     ?_assertEqual({api, 12, <<"No Such Method">>}, bravia:error_reason({12, <<"No Such Method">>}))].

%% What the sensor says.
format_test_() ->
    Base = #{configured => true, model => <<"KD-49X7500F">>, inputs => [<<"HDMI 2">>]},
    F = fun(R) -> bravia_sensor:format(maps:merge(Base, R)) end,
    [?_assertEqual(<<"Sony TV (KD-49X7500F): in standby. Connected inputs: HDMI 2.">>,
                   F(#{power => standby, volume => undefined, playing => undefined})),
     ?_assertEqual(<<"Sony TV (KD-49X7500F): on, showing HDMI 2, volume 15. Connected inputs: HDMI 2.">>,
                   F(#{power => active, volume => #{volume => 15, mute => false},
                       playing => #{kind => input, title => <<"HDMI 2">>}})),
     ?_assertEqual(<<"Sony TV (KD-49X7500F): on, watching channel 002 ABC TV (News), volume 9 (muted). "
                     "Connected inputs: HDMI 2.">>,
                   F(#{power => active, volume => #{volume => 9, mute => true},
                       playing => #{kind => broadcast, title => <<"ABC TV">>, channel => <<"002">>,
                                    programme => <<"News">>}})),
     ?_assertEqual(<<"Sony TV (KD-49X7500F): on, in an app, volume 20. Connected inputs: HDMI 2.">>,
                   F(#{power => active, volume => #{volume => 20, mute => false}, playing => app})),
     ?_assertEqual(<<"Sony TV (KD-49X7500F): on, volume 20. Connected inputs: HDMI 2. "
                     "(Set the TV's IP-control key, bravia psk, to see what's playing).">>,
                   F(#{power => active, volume => #{volume => 20, mute => false}, playing => needs_key})),
     ?_assertMatch(<<"The TV isn't set up", _/binary>>, bravia_sensor:format(#{configured => false}))].

remote_keys_test() ->
    R = j(<<"[{\"bundled\":true,\"type\":\"IR_REMOTE_BUNDLE_TYPE_RESERVED01\"},"
            "[{\"name\":\"Num1\",\"value\":\"AAAAAQAAAAEAAAAAAw==\"},"
            "{\"name\":\"Play\",\"value\":\"AAAAAgAAAJcAAAAaAw==\"}]]">>),
    ?assertEqual({ok, [{<<"Num1">>, <<"AAAAAQAAAAEAAAAAAw==">>}, {<<"Play">>, <<"AAAAAgAAAJcAAAAaAw==">>}]},
                 bravia:parse_remote_keys(R)).
