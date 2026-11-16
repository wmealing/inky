-module(device_tool_tests).

-include_lib("eunit/include/eunit.hrl").

-define(NOW, 1793400000).

row(Name, Owner, Online, Seen) ->
    #{name => Name, owner => Owner, ip => <<"192.168.1.9">>, mac => <<"aa:bb:cc:dd:ee:ff">>,
      online => Online, seen => Seen}.

table_test() ->
    T = device_tool:table([row(<<"Old phone">>, <<"-">>, false, ?NOW - 3 * 86400 - 7200),
                           row(<<"Graviton">>, <<"Wade">>, true, ?NOW),
                           row(<<"Ghost">>, <<"-">>, false, undefined),
                           row(<<"Mac">>, <<"Wade">>, false, ?NOW - 600)], ?NOW),
    [Summary, <<>>, Header, Online, <<>> | Lines0] = binary:split(T, <<"\n">>, [global]),
    ?assertEqual(<<"4 devices, 1 online now.">>, Summary),
    ?assertMatch(<<"Device ", _/binary>>, Header),
    %% Online, a gap, then most recently seen, never-seen last.
    Lines = [Online | Lines0],
    ?assertEqual([<<"Graviton">>, <<"Mac">>, <<"Old">>, <<"Ghost">>],
                 [hd(binary:split(L, <<" ">>)) || L <- Lines]),
    ?assertEqual([<<"now">>, <<"10m">>, <<"3d 2h">>, <<"never">>],
                 [lists:last(binary:split(L, <<"  ">>, [global, trim_all])) || L <- Lines]),
    %% Columns line up: every row puts the IP at the same offset.
    Offsets = [element(1, binary:match(L, <<"192.168.1.9">>)) || L <- Lines],
    ?assertEqual(1, length(lists:usort(Offsets))).

%% Telegram wraps wider monospace lines, which breaks the columns.
fits_telegram_test() ->
    Long = row(<<"Nest-Doorbell-Battery-Living-Room-Upstairs">>, <<"Athene">>, false, ?NOW - 777777),
    T = device_tool:table([Long, row(<<"Mac">>, <<"Wade">>, true, ?NOW)], ?NOW),
    Lines = binary:split(T, <<"\n">>, [global]),
    ?assert(lists:max([string:length(L) || L <- Lines]) =< 50),
    ?assertMatch({match, _}, re:run(T, <<"Nest-Doorbell-Battery-\x{2026}"/utf8>>, [unicode])).

%% Online devices are ordered by last seen too; no gap without older ones.
online_only_test() ->
    T = device_tool:table([row(<<"Beta">>, <<"-">>, true, ?NOW - 30),
                           row(<<"Alpha">>, <<"-">>, true, ?NOW - 60),
                           row(<<"Gamma">>, <<"-">>, true, ?NOW)], ?NOW),
    [_, <<>>, _ | Lines] = binary:split(T, <<"\n">>, [global]),
    ?assertEqual([<<"Gamma">>, <<"Beta">>, <<"Alpha">>],
                 [hd(binary:split(L, <<" ">>)) || L <- Lines]).

empty_test() ->
    ?assertEqual(<<"No devices are being tracked yet.">>, device_tool:table([], ?NOW)).

matches_test_() ->
    [?_assert(device_tool:matches(T)) || T <- [<<"list all devices">>, <<"list all devices narby">>,
                                               <<"what devices are aonline ?">>,
                                               <<"what's on the network">>, <<"anything connected?">>]].

%% Answered directly, before the model.
list_request_test_() ->
    [?_assert(device_tool:is_list_request(T))
     || T <- [<<"list all devices">>, <<"list all devices nearby">>,
              <<"list all devices on the network">>, <<"show networked devices">>,
              <<"List all devices.">>, <<"show me all the devices on my network">>,
              <<"what devices are online?">>, <<"what are the devices you know about">>,
              <<"/devices">>, <<"list connected devices">>]].

%% Anything more specific is left to the model (and its tools).
not_a_list_request_test_() ->
    [?_assertNot(device_tool:is_list_request(T))
     || T <- [<<"list all devices that belong to wade">>, <<"where is graviton">>,
              <<"how many devices are online">>, <<"list all files">>,
              <<"is the dryer one of the devices">>]].
