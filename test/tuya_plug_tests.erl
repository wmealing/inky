-module(tuya_plug_tests).

-include_lib("eunit/include/eunit.hrl").

%% A PC191HA's real status (the bedroom light, Nov 2026).
pc191ha_test() ->
    Dps = #{<<"1">> => true, <<"9">> => 0, <<"17">> => 4, <<"18">> => 64, <<"19">> => 94,
            <<"20">> => 2466, <<"21">> => 1, <<"22">> => 2324, <<"23">> => 400,
            <<"24">> => 926, <<"25">> => 5736, <<"26">> => 0, <<"38">> => <<"memory">>,
            <<"40">> => <<"relay">>},
    ?assertEqual({ok, #{on => true, watts => 9.4, volts => 246.6, milliamps => 64}},
                 tuya_plug:parse(Dps)).

%% A PC192HA: an outlet and USB ports, no energy figures.
pc192ha_test() ->
    Dps = #{<<"1">> => true, <<"2">> => false, <<"9">> => 0, <<"10">> => 0,
            <<"38">> => <<"memory">>, <<"41">> => false},
    ?assertEqual({ok, #{on => true, usb => false}}, tuya_plug:parse(Dps)).

unexpected_test() ->
    ?assertMatch({error, {unexpected_dps, _}}, tuya_plug:parse(#{<<"20">> => true})).

plugs() ->
    [#{name => N} || N <- [<<"bedroom light">>, <<"Switch 2">>, <<"Switch 3">>, <<"usb and power">>]].

pick_test() ->
    ?assertMatch({ok, #{name := <<"bedroom light">>}}, tuya_plug:pick(<<"light">>, plugs())),
    ?assertMatch({ok, #{name := <<"Switch 2">>}}, tuya_plug:pick(<<"switch 2">>, plugs())),
    ?assertMatch({ok, #{name := <<"usb and power">>}}, tuya_plug:pick(<<"USB and power">>, plugs())),
    ?assertEqual({error, {ambiguous, [<<"Switch 2">>, <<"Switch 3">>]}}, tuya_plug:pick(<<"switch">>, plugs())),
    ?assertEqual({error, {unknown, <<"tv">>}}, tuya_plug:pick(<<"tv">>, plugs())).

parse_command_test() ->
    ?assertEqual(status, tuya_command:parse(<<>>)),
    ?assertEqual({switch, <<"bedroom light">>, main, false}, tuya_command:parse(<<"bedroom light off">>)),
    ?assertEqual({switch, <<"Switch 2">>, main, true}, tuya_command:parse(<<"Switch 2 ON">>)),
    ?assertEqual({switch, <<"usb and power">>, usb, false}, tuya_command:parse(<<"usb and power usb off">>)),
    ?assertMatch({unknown, _}, tuya_command:parse(<<"heater toggle">>)),
    ?assertMatch({unknown, _}, tuya_command:parse(<<"off">>)).

spoken_test() ->
    ?assertEqual({switch, <<"bedroom light">>, false}, tuya_command:spoken(<<"turn off the bedroom light">>)),
    ?assertEqual({switch, <<"heater">>, true}, tuya_command:spoken(<<"Switch the heater on please.">>)),
    ?assertEqual({switch, <<"fan">>, false}, tuya_command:spoken(<<"fan off">>)),
    ?assertEqual({switch, <<"switch 3">>, true}, tuya_command:spoken(<<"turn on switch 3">>)),
    ?assertEqual(none, tuya_command:spoken(<<"what's the weather">>)).

describe_test() ->
    ?assertEqual(<<"bedroom light: on, 9.4 W.">>,
                 tuya_command:describe(<<"bedroom light">>, #{on => true, watts => 9.4, volts => 246.6})),
    ?assertEqual(<<"Switch 2: off.">>, tuya_command:describe(<<"Switch 2">>, #{on => false, watts => 0.0})),
    ?assertEqual(<<"usb and power: on, USB off.">>,
                 tuya_command:describe(<<"usb and power">>, #{on => true, usb => false})).
