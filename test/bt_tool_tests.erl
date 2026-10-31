-module(bt_tool_tests).

-include_lib("eunit/include/eunit.hrl").

request_test_() ->
    Yes = [<<"/bluetooth">>, <<"/devices bluetooth">>, <<"/bt">>,
           <<"What bluetooth devices can you see?">>, <<"list bluetooth devices">>,
           <<"show me bluetooth">>, <<"any BLE devices nearby?">>,
           <<"which bluetooth things are around">>],
    No = [<<"list all devices">>, <<"/devices">>, <<"who's home?">>,
          <<"my bluetooth headphones are flat">>, <<"blessed be">>],
    [?_assert(bt_tool:is_request(T)) || T <- Yes] ++
        [?_assertNot(bt_tool:is_request(T)) || T <- No].

maker_test() ->
    ?assertEqual(<<"Samsung">>, bt_tool:maker(16#0075)),
    ?assertEqual(<<"Apple">>, bt_tool:maker(16#004c)),
    ?assertEqual(<<"0x1234">>, bt_tool:maker(16#1234)),
    ?assertEqual(<<"OMRON">>, bt_tool:maker(<<"OMRON HEALTHCARE Co., L..">>)),
    ?assertEqual(<<"-">>, bt_tool:maker(undefined)).

table_test() ->
    Rows = [#{mac => <<"67:9c:20:43:5b:97">>, name => undefined, rssi => -84, type => random,
              maker => 16#0075, paired => false},
            #{mac => <<"48:5f:99:88:1c:80">>, name => <<"TV">>, rssi => -42, type => public,
              maker => 16#000f, paired => false},
            #{mac => <<"d7:b6:7e:73:1e:a1">>, name => <<"A very long device name indeed">>,
              rssi => undefined, type => random, maker => undefined, paired => true}],
    T = bt_tool:table(Rows, 40),
    [Intro, <<>>, Header, Tv, Phone, Paired] = binary:split(T, <<"\n">>, [global]),
    ?assertMatch({match, _}, re:run(Intro, "^3 Bluetooth devices heard 40s ago")),
    ?assertMatch({match, _}, re:run(Intro, "appear twice")),
    ?assertMatch({match, _}, re:run(Header, "^Device +Maker +dBm +Address$")),
    ?assertMatch({match, _}, re:run(Tv, "^TV +Broadcom +-42 +fixed$")),
    ?assertMatch({match, _}, re:run(Phone, "^67:9c:20:43:5b:97 +Samsung +-84 +rotating$")),
    ?assertMatch({match, _}, re:run(Paired, "paired$")),
    [?assert(string:length(L) =< 50) || L <- [Header, Tv, Phone, Paired]].

empty_test() ->
    ?assertEqual(<<"The last Bluetooth scan (5s ago) heard nothing.">>, bt_tool:table([], 5)).

%% A name given in chat beats what the device calls itself.
tracked_name_test() ->
    Row = #{mac => <<"c7:1e:5a:36:57:a4">>, name => <<"BLESmart_00000480C71E5A3657A4">>,
            tracked_name => <<"Blood pressure monitor">>, rssi => -82, type => random,
            maker => 16#020e, paired => false},
    T = bt_tool:table([Row], 5),
    ?assertMatch({match, _}, re:run(T, "\nBlood pressure monitor +Omron +-82 +fixed$")),
    ?assertEqual(nomatch, re:run(T, "BLESmart")).
