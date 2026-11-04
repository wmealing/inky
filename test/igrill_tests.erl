-module(igrill_tests).

-include_lib("eunit/include/eunit.hrl").

-define(DEV, "/org/bluez/hci0/dev_70_91_8F_01_02_03").

device_path_test() ->
    ?assertEqual(?DEV, igrill:device_path(<<"hci0">>, <<"70:91:8f:01:02:03">>)).

%% Characteristics only: not the device, its services or descriptors, nor
%% another device's.
char_paths_test() ->
    Tree = <<"/\n/org\n/org/bluez\n/org/bluez/hci0\n", ?DEV, "\n",
             ?DEV, "/service000c\n", ?DEV, "/service000c/char000d\n",
             ?DEV, "/service000c/char000d/desc000f\n", ?DEV, "/service0010/char0011\n",
             "/org/bluez/hci0/dev_48_5F_99_88_1C_80/service000c/char000d\n">>,
    ?assertEqual([?DEV "/service000c/char000d", ?DEV "/service0010/char0011"],
                 igrill:char_paths(Tree, ?DEV)).

%% As busctl 259 prints them: one object per property, a call's reply whole.
decode_json_test() ->
    ?assertEqual([true, false, <<"iGrill_mini">>],
                 igrill:decode_json(<<"{\"type\":\"b\",\"data\":true}\n{\"type\":\"b\",\"data\":false}\n"
                                      "{\"type\":\"s\",\"data\":\"iGrill_mini\"}\n">>)),
    ?assertEqual([#{<<"type">> => <<"ay">>, <<"data">> => [[54, 0]]}],
                 igrill:decode_json(<<"{\"type\":\"ay\",\"data\":[[54,0]]}\n">>)).

temp_test() ->
    ?assertEqual(54, igrill:decode_temp(<<54, 0>>)),
    ?assertEqual(300, igrill:decode_temp(<<44, 1>>)),
    ?assertEqual(undefined, igrill:decode_temp(<<16#30, 16#f8>>)),   %% 63536: unplugged
    ?assertEqual(undefined, igrill:decode_temp(<<>>)).

threshold_test() ->
    ?assertEqual(<<16#30, 16#f8, 63, 0>>, igrill:encode_threshold(63)),
    ?assertEqual(<<16#30, 16#f8, 16#30, 16#f8>>, igrill:encode_threshold(undefined)),
    ?assertEqual(63, igrill:decode_threshold(igrill:encode_threshold(63))),
    ?assertEqual(undefined, igrill:decode_threshold(igrill:encode_threshold(undefined))),
    ?assertEqual(undefined, igrill:decode_threshold(<<1, 2>>)).

unit_test() ->
    ?assertEqual(f, igrill:decode_unit(<<0>>)),
    ?assertEqual(c, igrill:decode_unit(<<1>>)).

target_value_test() ->
    ?assertEqual({ok, 63}, igrill:target_value(63, undefined, c)),
    ?assertEqual({ok, 63}, igrill:target_value(145, f, c)),
    ?assertEqual({ok, 145}, igrill:target_value(63, c, f)),
    ?assertEqual({error, {out_of_range, 300, c}}, igrill:target_value(400, undefined, c)),
    ?assertEqual({error, {out_of_range, 300, c}}, igrill:target_value(0, c, c)).

error_kind_test() ->
    ?assertEqual(not_seen, igrill:error_kind(
                             <<"Failed to get property Connected on interface org.bluez.Device1: Method \"Get\" "
                               "with signature \"ss\" on interface \"org.freedesktop.DBus.Properties\" doesn't exist">>)),
    ?assertEqual(already, igrill:error_kind(<<"Call failed: Operation already in progress">>)),
    ?assertEqual(other, igrill:error_kind(<<"Call failed: le-connection-abort-by-local">>)).

%%--------------------------------------------------------------------
%% The sensor's state and alerts
%%--------------------------------------------------------------------

reading(Temp, Target) -> reading(Temp, Target, 80).
reading(Temp, Target, Battery) ->
    #{connected => true, name => <<"iGrill_mini">>, unit => c, battery => Battery,
      probes => [#{probe => 1, temp => Temp, target => Target}]}.
away(State) -> #{connected => false, last => maps:get(last, State)}.

run(Readings) ->
    {ok, S0} = igrill_sensor:init(),
    lists:foldl(fun(R, {S, _}) ->
                        R1 = case R of away -> away(S); _ -> R end,
                        S1 = igrill_sensor:step(R1, 1000, S),
                        {S1, [K || {K, _} <- igrill_sensor:alerts(R1, S1)]}
                end, {S0, []}, Readings).

keys(Readings) -> element(2, run(Readings)).

done_test() ->
    ?assertEqual([], keys([reading(50, 63)])),
    ?assertEqual([{done, 1}], keys([reading(50, 63), reading(63, 63)])).

%% Cooling back under the target doesn't clear it, so it's said once.
done_holds_test() ->
    ?assertEqual([{done, 1}], keys([reading(64, 63), reading(62, 63), reading(64, 63)])).

%% A new target starts over.
done_new_target_test() ->
    ?assertEqual([], keys([reading(64, 63), reading(64, 70)])).

unplugged_test() ->
    ?assertEqual([{unplugged, 1}], keys([reading(50, 63), reading(undefined, 63)])),
    %% Only once,
    ?assertEqual([], keys([reading(50, 63), reading(undefined, 63), reading(undefined, 63)])),
    %% and not after it was done, or with no target.
    ?assertEqual([], keys([reading(63, 63), reading(undefined, 63)])),
    ?assertEqual([], keys([reading(50, undefined), reading(undefined, undefined)])).

gone_test() ->
    ?assertEqual([gone], keys([reading(50, 63), away])),
    ?assertEqual([gone], keys([reading(50, 63), away, away])),
    ?assertEqual([], keys([reading(50, 63), away, reading(52, 63)])),
    ?assertEqual([], keys([reading(63, 63), away])),
    ?assertEqual([], keys([away])).

battery_test() ->
    ?assertEqual([battery_low], keys([reading(50, undefined, 10)])),
    %% It stays low until 5 points over the line, and away keeps it.
    ?assertEqual([battery_low], keys([reading(50, undefined, 10), reading(50, undefined, 17)])),
    ?assertEqual([battery_low], keys([reading(50, undefined, 10), away])),
    ?assertEqual([], keys([reading(50, undefined, 10), reading(50, undefined, 20)])).

alert_text_test() ->
    {S, _} = run([reading(50, 63)]),
    S1 = igrill_sensor:step(reading(63, 63), 1000, S),
    ?assertEqual([{{done, 1}, <<"The probe has reached its 63°C target."/utf8>>}],
                 igrill_sensor:alerts(reading(63, 63), S1)),
    S2 = igrill_sensor:step(away(S), 1000, S),
    ?assertMatch([{gone, <<"Lost the iGrill mid-cook: the probe was at 50°C of 63°C. "/utf8, _/binary>>}],
                 igrill_sensor:alerts(away(S), S2)).

format_test() ->
    ?assertEqual(<<"iGrill_mini: the probe 54°C, target 63°C (9° to go); battery 80%."/utf8>>,
                 igrill_sensor:format(reading(54, 63))),
    ?assertEqual(<<"iGrill_mini: the probe unplugged; battery 80%."/utf8>>,
                 igrill_sensor:format(reading(undefined, undefined))),
    ?assertEqual(<<"The iGrill is off or out of range.">>,
                 igrill_sensor:format(#{connected => false, last => undefined})).

%%--------------------------------------------------------------------
%% /grill
%%--------------------------------------------------------------------

parse_test() ->
    ?assertEqual(help, igrill_command:parse(<<"">>)),
    ?assertEqual(status, igrill_command:parse(<<"status">>)),
    ?assertEqual({target, 1, {63, undefined}}, igrill_command:parse(<<"63">>)),
    ?assertEqual({target, 1, {63, undefined}}, igrill_command:parse(<<"target 63">>)),
    ?assertEqual({target, 1, {145, f}}, igrill_command:parse(<<"145F">>)),
    ?assertEqual({target, 1, {63, c}}, igrill_command:parse(<<"63°c"/utf8>>)),
    ?assertEqual({target, 2, {63, undefined}}, igrill_command:parse(<<"probe 2 to 63">>)),
    ?assertEqual({target, 1, off}, igrill_command:parse(<<"off">>)),
    ?assertEqual({target, 2, off}, igrill_command:parse(<<"2 off">>)),
    ?assertMatch({unknown, _}, igrill_command:parse(<<"hot">>)),
    ?assertMatch({unknown, _}, igrill_command:parse(<<"9 63">>)).

handle_pass_test() ->
    ?assertEqual(pass, igrill_command:handle(<<"how's the grill?">>, #{})).
