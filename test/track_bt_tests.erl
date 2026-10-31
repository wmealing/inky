-module(track_bt_tests).

%% Parsing bluetoothctl, and which addresses are stable enough to discover.
%% The scan output is real, from the NUC's BlueZ 5.86, colour codes included.

-include_lib("eunit/include/eunit.hrl").
-include("track.hrl").

-define(SCAN,
        "SetDiscoveryFilter success\n"
        "Discovery started\n"
        "[\e[0;93mCHG\e[0m] Controller 14:14:16:AB:B4:CA Discovering: yes\n"
        "[\e[0;93mCHG\e[0m] Device 4B:C1:1F:0E:8F:17 RSSI: 0xffffff9d (-99)\n"
        "[\e[0;93mCHG\e[0m] Device 48:5F:99:88:1C:80 AddressType: public\n"
        "[\e[0;92mNEW\e[0m] Device 6C:DD:27:A7:95:A4 6C-DD-27-A7-95-A4\n"
        "[\e[0;93mCHG\e[0m] Device 48:5F:99:88:1C:80 RSSI: 0xffffffd6 (-42)\n"
        "[\e[0;93mCHG\e[0m] Device 48:5F:99:88:1C:80 Name: TV\n"
        "[\e[0;93mCHG\e[0m] Device 48:5F:99:88:1C:80 ManufacturerData.Key: 0x000f (15)\n"
        "[\e[0;93mCHG\e[0m] Device 48:5F:99:88:1C:80 ManufacturerData.Value:\n"
        "  10 05 08 1c 7d 80 4e                             ....}.N         \n"
        "[\e[0;92mNEW\e[0m] Device 4B:C1:1F:0E:8F:18 Seren's Bedroom\n"
        "[\e[0;93mCHG\e[0m] Device 11:22:33:44:55:66 Connected: no\n"
        "[\e[0;91mDEL\e[0m] Device D7:B6:7E:73:1E:A1 D7-B6-7E-73-1E-A1\n").

parse_scan_test() ->
    {ok, Heard} = track_bt:parse_scan(?SCAN),
    ?assertEqual(#{rssi => -99, name => undefined}, maps:get(<<"4b:c1:1f:0e:8f:17">>, Heard)),
    ?assertEqual(#{rssi => -42, name => <<"TV">>, maker => 16#0f}, maps:get(<<"48:5f:99:88:1c:80">>, Heard)),
    %% A new device's alias is its dashed MAC: no name.
    ?assertEqual(#{rssi => undefined, name => undefined}, maps:get(<<"6c:dd:27:a7:95:a4">>, Heard)),
    ?assertEqual(<<"Seren's Bedroom">>, maps:get(name, maps:get(<<"4b:c1:1f:0e:8f:18">>, Heard))),
    %% Connection changes and deletions aren't sightings; the controller isn't a device.
    ?assertNot(maps:is_key(<<"11:22:33:44:55:66">>, Heard)),
    ?assertNot(maps:is_key(<<"d7:b6:7e:73:1e:a1">>, Heard)),
    ?assertNot(maps:is_key(<<"14:14:16:ab:b4:ca">>, Heard)),
    ?assertEqual(4, map_size(Heard)).

%% Lines before discovery starts are the cache, not sightings.
parse_scan_ignores_before_start_test() ->
    Out = "[NEW] Device AA:BB:CC:DD:EE:FF Old\nDiscovery started\n",
    ?assertEqual({ok, #{}}, track_bt:parse_scan(Out)).

parse_scan_error_test() ->
    ?assertEqual({error, {scan, <<"No default controller available">>}},
                 track_bt:parse_scan("No default controller available\n")),
    ?assertEqual({error, {scan, <<>>}}, track_bt:parse_scan("")).

parse_scan_old_rssi_test() ->
    {ok, Heard} = track_bt:parse_scan("Discovery started\n[CHG] Device AA:BB:CC:DD:EE:FF RSSI: -61\n"),
    ?assertEqual(-61, maps:get(rssi, maps:get(<<"aa:bb:cc:dd:ee:ff">>, Heard))).

parse_info_test() ->
    ?assertEqual(#{type => public, name => <<"TV">>, rssi => -43, maker => 16#0f},
                 track_bt:parse_info("Device 48:5F:99:88:1C:80 (public)\n\tName: TV\n\tAlias: TV\n"
                                     "\tPaired: no\n\tManufacturerData.Key: 0x000f (15)\n"
                                     "\tRSSI: 0xffffffd5 (-43)\n")),
    ?assertEqual(#{type => random, name => undefined, rssi => undefined, maker => undefined},
                 track_bt:parse_info("Device 6C:DD:27:A7:95:A4 (random)\n\tAlias: 6C-DD-27-A7-95-A4\n")),
    %% No manufacturer data: the company's service UUID names it.
    ?assertEqual(<<"Google">>,
                 maps:get(maker, track_bt:parse_info(
                                   "Device 4B:C1:1F:0E:8F:17 (random)\n"
                                   "\tUUID: Google                    (0000fea0-0000-1000-8000-00805f9b34fb)\n"
                                   "\tRSSI: 0xffffff9d (-99)\n"))),
    ?assertEqual(#{type => random, name => undefined, rssi => undefined, maker => undefined},
                 track_bt:parse_info("Device AA:BB:CC:DD:EE:FF not available\n")),
    ?assertEqual(#{type => random, name => undefined, rssi => undefined, maker => undefined},
                 track_bt:parse_info("")).

scan_maker_test() ->
    {ok, Heard} = track_bt:parse_scan(?SCAN),
    ?assertEqual(16#0f, maps:get(maker, maps:get(<<"48:5f:99:88:1c:80">>, Heard))).

parse_devices_test() ->
    ?assertEqual([{<<"48:5f:99:88:1c:80">>, <<"TV">>}, {<<"6c:dd:27:a7:95:a4">>, undefined}],
                 track_bt:parse_devices("Device 48:5F:99:88:1C:80 TV\n"
                                        "Device 6C:DD:27:A7:95:A4 6C-DD-27-A7-95-A4\n")),
    ?assertEqual([], track_bt:parse_devices("")),
    ?assertEqual([], track_bt:parse_devices("No default controller available\n")).

stable_test() ->
    ?assert(track_bt:stable(<<"48:5f:99:88:1c:80">>, public)),
    ?assert(track_bt:stable(<<"d7:b6:7e:73:1e:a1">>, random)),    %% static
    ?assertNot(track_bt:stable(<<"7b:d3:60:cb:1e:23">>, random)), %% resolvable private
    ?assertNot(track_bt:stable(<<"3b:d3:60:cb:1e:23">>, random)). %% non-resolvable

ident_test() ->
    ?assertEqual({ok, {bt, <<"48:5f:99:88:1c:80">>}}, track:validate_ident({bt, "48-5F-99-88-1C-80"})),
    ?assertEqual({error, bad_bt}, track:validate_ident({bt, <<"48:5f; reboot">>})),
    ?assertEqual(<<"bt:48:5f:99:88:1c:80">>, track:label({bt, <<"48:5f:99:88:1c:80">>})),
    ?assertMatch({ok, _}, track:validate_obs({bt, up})),
    ?assertMatch({error, _}, track:validate_obs({bt, sideways})).

bt_is_home_evidence_test() ->
    Now = 1000000,
    Dev = #track_device{id = watch, kind = watch},
    P = track_infer:infer(Dev, [{bt, Now - 30, {bt, up}}], undefined, {obs, {bt, up}}, Now, #{}),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(high, P#track_presence.confidence),
    ?assertEqual([bt], P#track_presence.evidence),
    Down = track_infer:infer(Dev, [{bt, Now - 30, {bt, down}}], undefined, tick, Now, #{}),
    ?assertEqual(unknown, Down#track_presence.macro).
