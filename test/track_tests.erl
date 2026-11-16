-module(track_tests).

%% Validation and parsing: everything that stands between the outside world
%% and track_engine.

-include_lib("eunit/include/eunit.hrl").
-include("track.hrl").

norm_ident_test() ->
    ?assertEqual({mac, <<"aa:bb:cc:dd:ee:ff">>}, track:norm_ident({mac, "AA-BB-CC-DD-EE-FF"})),
    ?assertEqual({owntracks, <<"wade">>, <<"pixel">>}, track:norm_ident({owntracks, wade, "pixel"})).

validate_ident_test() ->
    ?assertMatch({ok, {mac, _}}, track:validate_ident({mac, <<"aa:bb:cc:dd:ee:ff">>})),
    ?assertEqual({error, bad_mac}, track:validate_ident({mac, <<"aa:bb">>})),
    ?assertMatch({ok, {ip, <<"192.168.1.20">>}}, track:validate_ident({ip, "192.168.1.20"})),
    ?assertEqual({error, bad_ip}, track:validate_ident({ip, <<"192.168.1.20; rm -rf /">>})),
    ?assertMatch({ok, {ble, _}}, track:validate_ident({ble, <<"tile:abcd">>})),
    ?assertEqual({error, bad_ble}, track:validate_ident({ble, <<>>})),
    ?assertEqual({error, unknown_ident_type}, track:validate_ident({bogus, 1})),
    ?assertEqual({error, bad_ident}, track:validate_ident({mac, 42})).

validate_obs_test() ->
    ?assertEqual({ok, {room, <<"lounge">>, 1.5}}, track:validate_obs({room, lounge, 1.5})),
    ?assertMatch({error, _}, track:validate_obs({room, <<"lounge">>, -1})),
    ?assertMatch({ok, _}, track:validate_obs({gps, -27.4, 153.0, 10})),
    ?assertMatch({error, _}, track:validate_obs({gps, 91, 153.0, 10})),
    ?assertMatch({ok, _}, track:validate_obs({lan, up})),
    ?assertMatch({error, _}, track:validate_obs({lan, sideways})),
    ?assertEqual({ok, {zone, <<"work">>, enter}}, track:validate_obs({zone, "work", enter})),
    ?assertEqual({error, unknown_obs_type}, track:validate_obs(hello)).

norm_mac_test() ->
    ?assertEqual(<<"0a:41:15:3d:ae:54">>, track_lan:norm_mac("a:41:15:3d:ae:54")),
    ?assertEqual(<<"3c:31:74:01:ba:87">>, track_lan:norm_mac("3C:31:74:1:BA:87")).

parse_arp_darwin_test() ->
    Out = "? (192.168.1.1) at 60:95:f8:b0:5e:48 on en0 ifscope [ethernet]\n"
          "? (192.168.1.20) at a:41:15:3d:ae:54 on en0 ifscope [ethernet]\n"
          "? (192.168.1.103) at (incomplete) on en0 ifscope [ethernet]\n",
    ?assertEqual([{<<"192.168.1.1">>, <<"60:95:f8:b0:5e:48">>, stale},
                  {<<"192.168.1.20">>, <<"0a:41:15:3d:ae:54">>, stale}],
                 track_lan:parse_arp(darwin, Out)).

parse_arp_linux_test() ->
    Out = "192.168.1.1 dev eth0 lladdr 60:95:f8:b0:5e:48 REACHABLE\n"
          "192.168.1.20 dev eth0 lladdr 0a:41:15:3d:ae:54 STALE\n"
          "192.168.1.21 dev eth0 lladdr 0a:41:15:3d:ae:55 router DELAY\n"
          "192.168.1.30 dev eth0  FAILED\n"
          "192.168.1.31 dev eth0 lladdr 0a:41:15:3d:ae:56 FAILED\n",
    ?assertEqual([{<<"192.168.1.1">>, <<"60:95:f8:b0:5e:48">>, reachable},
                  {<<"192.168.1.20">>, <<"0a:41:15:3d:ae:54">>, stale},
                  {<<"192.168.1.21">>, <<"0a:41:15:3d:ae:55">>, stale}],
                 track_lan:parse_arp(linux, Out)).

multicast_test() ->
    ?assert(track_lan:multicast(<<"01:00:5e:00:00:fb">>)),
    ?assert(track_lan:multicast(<<"33:33:00:00:00:01">>)),
    ?assert(track_lan:multicast(<<"ff:ff:ff:ff:ff:ff">>)),
    ?assertNot(track_lan:multicast(<<"60:95:f8:b0:5e:48">>)),
    %% Locally administered (randomised phone MACs) are still unicast.
    ?assertNot(track_lan:multicast(<<"0a:41:15:3d:ae:54">>)).

subnet_test() ->
    ?assertEqual({ok, {{192, 168, 1, 0}, 24}}, track_lan:parse_subnet("192.168.1.77/24")),
    ?assertMatch({error, _}, track_lan:parse_subnet("192.168.1.0/8")),
    ?assertMatch({error, _}, track_lan:parse_subnet(<<"nonsense">>)),
    Hosts = track_lan:subnet_hosts({{192, 168, 1, 0}, 24}),
    ?assertEqual(254, length(Hosts)),
    ?assertEqual({192, 168, 1, 1}, hd(Hosts)),
    ?assertEqual({192, 168, 1, 254}, lists:last(Hosts)),
    ?assertEqual(2, length(track_lan:subnet_hosts({{10, 0, 0, 0}, 30}))).

%% Only unnamed, unowned, discovered devices are forgotten for going unseen.
stale_unnamed_test() ->
    Now = 1800000000,
    Week = 7 * 86400,
    Bt = #track_device{id = {bt, <<"00:1d:a5:01:02:03">>}, name = <<"bt:00:1d:a5:01:02:03">>,
                       origin = discovered, meta = #{first_seen => Now - 30 * 86400}},
    ?assert(track:stale_unnamed(Bt, Now - Week, Now, Week)),
    ?assertNot(track:stale_unnamed(Bt, Now - Week + 60, Now, Week)),
    %% Never seen: counts from discovery.
    ?assert(track:stale_unnamed(Bt, undefined, Now, Week)),
    ?assertNot(track:stale_unnamed(Bt#track_device{meta = #{first_seen => Now - 60}},
                                   undefined, Now, Week)),
    %% A MAC on the LAN with no hostname is unnamed too.
    Lan = #track_device{id = {mac, <<"ea:8c:31:87:00:01">>}, name = <<"ea:8c:31:87:00:01">>,
                        origin = discovered},
    ?assert(track:stale_unnamed(Lan, Now - Week, Now, Week)),
    %% Named, owned or configured: kept.
    ?assertNot(track:stale_unnamed(Bt#track_device{name = <<"Tile">>}, Now - Week, Now, Week)),
    ?assertNot(track:stale_unnamed(Bt#track_device{subject = wade}, Now - Week, Now, Week)),
    ?assertNot(track:stale_unnamed(Bt#track_device{origin = config}, Now - Week, Now, Week)).

label_test() ->
    ?assertEqual(<<"wade_phone">>, track:label(wade_phone)),
    ?assertEqual(<<"aa:bb:cc:dd:ee:ff">>, track:label({mac, <<"aa:bb:cc:dd:ee:ff">>})),
    ?assertEqual(<<"ble:tile:1">>, track:label({ble, <<"tile:1">>})).

private_mac_test() ->
    ?assert(track:private_mac({mac, <<"0a:41:15:3d:ae:54">>})),
    ?assert(track:private_mac(<<"7a:49:f6:07:fe:1b">>)),
    ?assertNot(track:private_mac(<<"60:95:f8:b0:5e:48">>)),
    ?assertNot(track:private_mac({ble, <<"x">>})).

name_match_test_() ->
    M = fun track:name_match/2,
    Tab = [<<"Samsung Galaxy Tab A">>],
    [?_assertEqual(exact, M(<<"samsung galaxy tab a">>, Tab)),
     ?_assertEqual(exact, M(<<"wade phone">>, [<<"wade_phone">>])),
     ?_assertEqual(exact, M(<<"graviton">>, [<<"Graviton.local">>, <<"graviton">>])),
     %% Cut short by /devices, ellipsis and all.
     ?_assertEqual(part, M(<<"Samsung Galaxy T"/utf8, 16#2026/utf8>>, Tab)),
     ?_assertEqual(part, M(<<"Samsung Gal...">>, Tab)),
     ?_assertEqual(part, M(<<"galaxy tab">>, Tab)),
     ?_assertEqual(part, M(<<"Galaxy-Tab">>, Tab)),
     ?_assertEqual(words, M(<<"tab samsung">>, Tab)),
     ?_assertEqual(words, M(<<"sam gal">>, Tab)),
     ?_assertEqual(nomatch, M(<<"galaxy watch">>, Tab)),
     ?_assertEqual(nomatch, M(<<"">>, Tab)),
     ?_assertEqual(nomatch, M(<<"...">>, Tab)),
     %% The best of several names counts.
     ?_assertEqual(exact, M(<<"tv">>, [<<"Sony Bravia">>, <<"tv">>]))].
