-module(car_tests).

-include_lib("eunit/include/eunit.hrl").

%%--------------------------------------------------------------------
%% elm327
%%--------------------------------------------------------------------

single_frame_test() ->
    ?assertEqual({ok, #{<<"7E8">> => <<16#41, 16#0C, 16#1A, 16#F8>>}}, elm327_reply:parse(<<"7E8 04 41 0C 1A F8">>)).

padding_is_dropped_test() ->
    ?assertEqual({ok, #{<<"7E8">> => <<16#41, 16#0D, 16#2A>>}}, elm327_reply:parse(<<"7E8 03 41 0D 2A AA AA AA AA">>)).

two_ecus_test() ->
    {ok, P} = elm327_reply:parse(<<"SEARCHING...\r7E8 06 41 00 98 3B A0 13\r7EA 06 41 00 80 00 00 00\r">>),
    ?assertEqual([<<"7E8">>, <<"7EA">>], lists:sort(maps:keys(P))).

%% "\r\n" is a single grapheme to Gleam's string functions; it must still
%% split.
crlf_lines_test() ->
    {ok, P} = elm327_reply:parse(<<"7E8 03 41 0D 2A\r\n7EA 03 41 0D 2B">>),
    ?assertEqual(#{<<"7E8">> => <<16#41, 16#0D, 16#2A>>, <<"7EA">> => <<16#41, 16#0D, 16#2B>>}, P).

%% A VIN-style reply: a first frame of 20 bytes, then two consecutive ones.
multi_frame_test() ->
    {ok, #{<<"7E8">> := Payload}} =
        elm327_reply:parse(<<"7E8 10 14 49 02 01 4A 54 4D\r7E8 21 41 42 43 44 45 46 47\r7E8 22 48 49 4A 4B 4C 4D 4E">>),
    ?assertEqual(20, byte_size(Payload)),
    ?assertEqual(<<16#49, 2, 1, "JTMABCDEFGHIJKLMN">>, Payload).

no_spaces_test() ->
    ?assertEqual({ok, #{<<"7E8">> => <<16#41, 16#0D, 16#2A>>}}, elm327_reply:parse(<<"7E803410D2A">>)).

header_29_bit_test() ->
    ?assertEqual({ok, #{<<"18DAF110">> => <<16#41, 16#0D, 16#2A>>}}, elm327_reply:parse(<<"18 DA F1 10 03 41 0D 2A">>)).

errors_test() ->
    ?assertEqual({error, no_data}, elm327_reply:parse(<<"NO DATA">>)),
    ?assertEqual({error, unable_to_connect}, elm327_reply:parse(<<"SEARCHING...\rUNABLE TO CONNECT">>)),
    ?assertEqual({error, can_error}, elm327_reply:parse(<<"CAN ERROR">>)),
    ?assertEqual({error, unknown_command}, elm327_reply:parse(<<"?">>)),
    ?assertMatch({error, {unparsed, _}}, elm327_reply:parse(<<"7E8 ZZ 41">>)).

voltage_test() ->
    ?assertEqual({ok, 12.4}, elm327:voltage(<<"12.4V">>)),
    ?assertEqual({ok, 14.0}, elm327:voltage(<<"14V">>)),
    ?assertMatch({error, _}, elm327:voltage(<<"?">>)).

bdaddr_test() ->
    ?assertEqual({ok, <<16#32, 16#74, 16#22, 16#A5, 16#1D, 0, 1, 0>>}, elm327:bdaddr(<<"00:1D:A5:22:74:32">>, 1)),
    ?assertEqual({ok, <<16#32, 16#74, 16#22, 16#A5, 16#1D, 0, 3, 0>>}, elm327:bdaddr("00:1d:a5:22:74:32", 3)),
    ?assertEqual({error, bad_mac}, elm327:bdaddr(<<"00:1D:A5:22:74">>, 1)),
    ?assertEqual({error, bad_mac}, elm327:bdaddr(<<"00:1D:A5:22:74:ZZ">>, 1)).

clean_test() ->
    ?assertEqual(<<"ATZ\rELM327 v1.5">>, elm327:clean(<<"ATZ\r\rELM327 v1.5\r\r>">>)),
    ?assertEqual(<<"7E8 04 41 0C 1A F8">>, elm327:clean(<<"\r\n7E8 04 41 0C 1A F8 \r\r>">>)).

%%--------------------------------------------------------------------
%% obd
%%--------------------------------------------------------------------

request_test() ->
    ?assertEqual(<<"010C">>, obd:request(16#0C)),
    ?assertEqual(<<"01A6">>, obd:request(16#A6)).

supported_test() ->
    {ok, P} = elm327_reply:parse(<<"7E8 06 41 00 88 18 00 03\r7EA 06 41 00 80 00 00 00">>),
    ?assertEqual({[1, 5, 12, 13, 31], true}, obd:supported(P, 0)),
    {ok, P2} = elm327_reply:parse(<<"7E8 06 41 40 44 00 00 20">>),
    ?assertEqual({[16#42, 16#46, 16#5B], false}, obd:supported(P2, 16#40)).

value_prefers_engine_test() ->
    P = #{<<"7E8">> => <<16#41, 5, 123>>, <<"7EA">> => <<16#41, 5, 100>>},
    ?assertEqual({ok, <<123>>}, obd:value(P, 5)),
    ?assertEqual({ok, <<100>>}, obd:value(maps:remove(<<"7E8">>, P), 5)),
    ?assertEqual({error, nil}, obd:value(P, 12)).

decode_test() ->
    ?assertEqual([{rpm, 1726}], obd:decode(16#0C, <<26, 248>>)),
    ?assertEqual([{coolant, 83}], obd:decode(16#05, <<123>>)),
    ?assertEqual([{fuel, 63}], obd:decode(16#2F, <<161>>)),
    ?assertEqual([{hybrid_battery, 58}], obd:decode(16#5B, <<148>>)),
    ?assertEqual([{module_voltage, 14.09}], obd:decode(16#42, <<55, 10>>)),
    ?assertEqual([{mil, true}, {dtc_count, 1}], obd:decode(16#01, <<129, 7, 101, 0>>)),
    ?assertEqual([{odometer, 12345}], obd:decode(16#A6, <<123450:32>>)),
    ?assertEqual([], obd:decode(16#0C, <<1>>)).

dtc_test() ->
    ?assertEqual(<<"P0420">>, obd:dtc(<<4, 32>>)),
    ?assertEqual(<<"C1234">>, obd:dtc(<<16#52, 16#34>>)),
    ?assertEqual(<<"U0100">>, obd:dtc(<<193, 0>>)),
    ?assertEqual(<<"P0A80">>, obd:dtc(<<10, 128>>)).

dtcs_test() ->
    {ok, P} = elm327_reply:parse(<<"7E8 06 43 02 04 20 01 71\r7EA 04 43 01 0A 80">>),
    ?assertEqual([<<"P0171">>, <<"P0420">>, <<"P0A80">>], obd:dtcs(P, 3)),
    {ok, None} = elm327_reply:parse(<<"7E8 02 47 00">>),
    ?assertEqual([], obd:dtcs(None, 7)).

%%--------------------------------------------------------------------
%% elm327 against a fake adapter (a TCP socket: command/3 takes any stream)
%%--------------------------------------------------------------------

%% A command that times out leaves its late reply behind; the next command
%% mustn't take it for its own.
fake_link_test_() ->
    {setup, fun fake/0, fun({L, Pid}) -> exit(Pid, kill), gen_tcp:close(L) end,
     fun({L, _}) ->
             {ok, Port} = inet:port(L),
             {ok, S} = socket:open(inet, stream, tcp),
             ok = socket:connect(S, #{family => inet, addr => {127, 0, 0, 1}, port => Port}),
             [?_assertEqual({error, timeout}, elm327:command(S, <<"LATE">>, 100)),
              ?_test(late_reply_waiting(S)),
              ?_assertEqual({ok, <<"14.2V">>}, elm327:command(S, <<"ATRV">>)),
              ?_assertEqual({ok, <<"7E8 04 41 0C 1A F8">>}, elm327:command(S, <<"010C">>))]
     end}.

%% Until the late reply, prompt and all, is in the socket, unread: what
%% the next command's drain has to throw away. (A fixed sleep here lost the
%% race when the suite ran in parallel and the fake replied late.)
late_reply_waiting(S) ->
    {ok, Waiting} = socket:recv(S, 0, [peek], 5000),
    case binary:match(Waiting, <<">">>) of
        nomatch -> timer:sleep(10), late_reply_waiting(S);
        _ -> ok
    end.

fake() ->
    {ok, L} = gen_tcp:listen(0, [binary, {active, false}, {ip, {127, 0, 0, 1}}]),
    {L, spawn(fun() ->
                      {ok, C} = gen_tcp:accept(L),
                      ok = inet:setopts(C, [{packet, line}, {line_delimiter, $\r}]),
                      elm(C)
              end)}.

elm(C) ->
    case gen_tcp:recv(C, 0) of
        {ok, <<"LATE\r">>} -> timer:sleep(500), gen_tcp:send(C, <<"LATE REPLY\r\r>">>);
        {ok, <<"ATRV\r">>} -> gen_tcp:send(C, <<"14.2V\r\r>">>);
        {ok, <<"010C\r">>} -> gen_tcp:send(C, <<"7E8 04 41 0C 1A F8 \r\r>">>);
        {ok, _} -> gen_tcp:send(C, <<"?\r\r>">>)
    end,
    elm(C).

%%--------------------------------------------------------------------
%% car_sensor
%%--------------------------------------------------------------------

state() ->
    {ok, S} = car_sensor:init(),
    S.

running_snap() ->
    #{running => true, voltage => 14.2, dtcs => [<<"P0420">>], pending => [],
      values => #{speed => 42, rpm => 1726, coolant => 83, fuel => 63, hybrid_battery => 58}}.

parked_snap(V) -> #{running => false, voltage => V}.

due_test() ->
    S = state(),
    ?assert(car_sensor:due(100, S, undefined)),
    Parked = car_sensor:absorb(parked_snap(12.6), 100, S),
    ?assertNot(car_sensor:due(200, Parked, 150)),       %% reachable: hearing it changes nothing
    ?assert(car_sensor:due(700, Parked, undefined)),
    Away = car_sensor:unreachable(unreachable, 100, S),
    ?assertNot(car_sensor:due(200, Away, undefined)),
    ?assertNot(car_sensor:due(200, Away, 90)),          %% heard before the failed try
    ?assert(car_sensor:due(200, Away, 150)),            %% heard since: back home
    Running = car_sensor:absorb(running_snap(), 100, S),
    ?assert(car_sensor:due(160, Running, undefined)).

%% The ECUs sleep when parked, so a parked read keeps the last drive's codes.
codes_survive_parking_test() ->
    S2 = car_sensor:absorb(running_snap(), 100, state()),
    ?assertEqual([<<"P0420">>], maps:get(dtcs, S2)),
    S3 = car_sensor:absorb(parked_snap(12.6), 200, S2),
    ?assertEqual([<<"P0420">>], maps:get(dtcs, S3)).

battery_low_test() ->
    S1 = car_sensor:absorb(parked_snap(12.1), 100, state()),
    ?assert(maps:get(battery_low, S1)),
    ?assert(maps:get(battery_low, car_sensor:absorb(parked_snap(12.3), 200, S1))),   %% not recovered yet
    ?assertNot(maps:get(battery_low, car_sensor:absorb(parked_snap(12.5), 200, S1))),
    ?assertNot(maps:get(battery_low, car_sensor:absorb(running_snap(), 200, S1))).

alerts_test() ->
    Low = car_sensor:view(car_sensor:absorb(parked_snap(11.9), 100,
                                            car_sensor:absorb(running_snap(), 50, state()))),
    Alerts = car_sensor:alerts(Low, #{}),
    ?assertMatch([{battery_low, <<"The car's 12V battery is down to 11.9V", _/binary>>}, {{dtc, <<"P0420">>}, _}],
                 Alerts),
    ?assertEqual([], car_sensor:alerts(#{configured => false}, #{})),
    ?assertEqual(silent, car_sensor:resolved({pending, <<"P0420">>})).

format_test() ->
    T1 = car_sensor:format(car_sensor:view(car_sensor:absorb(running_snap(), 100, state()))),
    ?assertMatch({_, _}, binary:match(T1, <<"The car is running (12V system at 14.2V): 42 km/h, 1726 rpm">>)),
    ?assertMatch({_, _}, binary:match(T1, <<"Fault codes: P0420.">>)),
    T2 = car_sensor:format(car_sensor:view(car_sensor:absorb(parked_snap(12.6), 200,
                                                             car_sensor:absorb(running_snap(), 100, state())))),
    ?assertMatch({_, _}, binary:match(T2, <<"parked here, 12V battery at 12.6V">>)),
    ?assertMatch({_, _}, binary:match(T2, <<"fuel 63%, hybrid battery 58%">>)),
    Away = car_sensor:view(car_sensor:unreachable(unreachable, 100, state())),
    ?assertMatch({_, _}, binary:match(car_sensor:format(Away), <<"isn't answering">>)),
    Refused = car_sensor:view(car_sensor:unreachable(refused, 100, state())),
    ?assertMatch({_, _}, binary:match(car_sensor:format(Refused), <<"pairing it once">>)),
    ?assertMatch(<<"The car isn't set up", _/binary>>, car_sensor:format(#{configured => false})).

%%--------------------------------------------------------------------
%% car_command
%%--------------------------------------------------------------------

dongle_name_test() ->
    [?assert(car_command:dongle_name(N))
     || N <- [<<"OBDII">>, <<"ODBII">>, <<"V-LINK">>, <<"Vgate iCar Pro">>, <<"OBDLink CX">>, <<"vLinker MC">>]],
    [?assertNot(car_command:dongle_name(N)) || N <- [<<"TV">>, <<"Dryer">>, <<"iGrill_mini">>]].

command_passes_other_text_test() ->
    ?assertEqual(pass, car_command:handle(<<"/cart">>, #{})),
    ?assertEqual(pass, car_command:handle(<<"how's the car">>, #{})).


graph_days_test() ->
    ?assertEqual({ok, 2}, car_command:graph_days(<<"graph">>)),
    ?assertEqual({ok, 7}, car_command:graph_days(<<"graph 7">>)),
    ?assertEqual({ok, 14}, car_command:graph_days(<<"chart 14 days">>)),
    ?assertEqual({ok, 1}, car_command:graph_days(<<"graph 0">>)),
    ?assertEqual(error, car_command:graph_days(<<"graphs">>)).

%%--------------------------------------------------------------------
%% car_history
%%--------------------------------------------------------------------

history_round_trip_test() ->
    Path = filename:join(os:getenv("TMPDIR", "/tmp"),
                         "car_history_" ++ integer_to_list(erlang:unique_integer([positive])) ++ ".log"),
    try
        ok = car_history:record(Path, 100, parked_snap(12.6)),
        ok = car_history:record(Path, 200, running_snap()),
        ?assertEqual([{100, 12.6, false}, {200, 14.2, true}], car_history:read(Path))
    after
        file:delete(Path)
    end.

%% A write cut short, or anything else, is skipped.
history_skips_broken_lines_test() ->
    ?assertEqual([{1, 11.3, false}], car_history:parse(<<"1,11.30,p\n17631\nx,12.0,p\n2,12.00,q\n">>)).

chart_test() ->
    Samples = [{I * 600, 12.6 - I * 0.005, false} || I <- lists:seq(0, 287)] ++ [{3000, 14.2, true}],
    Chart = car_history:render(Samples, 0, 2 * 86400, 12.2),
    Lines = string:split(Chart, <<"\n">>, all),
    ?assertEqual(13, length(Lines)),                                     %% 8 rows, axis, dates, 3 of summary
    ?assert(lists:all(fun(L) -> string:length(L) =< 50 end, Lines)),     %% Telegram Desktop's width
    ?assertMatch({_, _}, binary:match(Chart, <<"*">>)),
    ?assertMatch({_, _}, binary:match(Chart, <<"Lowest 11.1">>)),
    ?assertMatch({_, _}, binary:match(Chart, <<"288 readings parked, 1 running (not shown)">>)).

chart_without_parked_readings_test() ->
    ?assertMatch(<<"No parked 12V readings in that time (only while running)", _/binary>>,
                 car_history:render([{10, 14.0, true}], 0, 100, 12.2)).

%% Each row's label is its own voltage, and the threshold is drawn even when
%% every reading is well over it.
chart_scale_test() ->
    Flat = [{I * 600, 12.45, false} || I <- lists:seq(0, 287)],
    Chart = car_history:render(Flat, 0, 2 * 86400, 12.2),
    Labels = [L || <<L:5/binary, "|", _/binary>> <- string:split(Chart, <<"\n">>, all)],
    ?assertEqual(8, length(Labels)),
    ?assertEqual(length(Labels), length(lists:usort(Labels))),
    ?assertMatch({_, _}, binary:match(Chart, <<" 12.2|-----">>)),
    Falling = [{I * 600, 12.6 - I * 0.005, false} || I <- lists:seq(0, 287)],
    ?assertMatch({_, _}, binary:match(car_history:render(Falling, 0, 2 * 86400, 12.2), <<" 12.2|">>)).

%% "Now" is the newest reading, parked or not.
chart_now_running_test() ->
    Chart = car_history:render([{100, 12.5, false}, {200, 14.1, true}], 0, 300, 12.2),
    ?assertMatch({_, _}, binary:match(Chart, <<"Now    14.10V">>)),
    ?assertMatch({_, _}, binary:match(Chart, <<" running\n">>)),
    ?assertMatch({_, _}, binary:match(Chart, <<"Lowest 12.50V">>)).

history_prune_test() ->
    Path = filename:join(os:getenv("TMPDIR", "/tmp"),
                         "car_history_" ++ integer_to_list(erlang:unique_integer([positive])) ++ ".log"),
    try
        [ok = car_history:record(Path, I, parked_snap(12.5)) || I <- lists:seq(1, 10)],
        ok = car_history:prune(Path, 1000),
        ?assertEqual(10, length(car_history:read(Path))),
        ok = car_history:prune(Path, 100),
        ?assertEqual(lists:seq(6, 10), [At || {At, _, _} <- car_history:read(Path)])
    after
        file:delete(Path)
    end.
