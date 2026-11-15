-module(car_sensor).

%% The car (car): its 12V battery, and from its last drive speed, rpm,
%% coolant, fuel, hybrid battery and fault codes.
%%
%% The sensor ticks every 30s but only opens a session when one is due
%% (due/3):
%%   running   every `interval' s (60)
%%   parked    every `parked_interval' s (600): the 12V battery, slowly
%%   away      every `away_interval' s (1800), and as soon as track_bt
%%             hears the dongle again -- the car coming home
%% Between sessions the tick returns what the state holds, so the reading
%% never goes stale for nothing.
%%
%% State carries across sessions what a parked car can't say: the last
%% drive's values and fault codes (the ECUs are asleep when parked), the
%% supported PIDs (read once), and battery_low. Each answer from the dongle
%% is also a {bt, up} to the tracker, so the car shows in "who's home".
%% Every reading also goes to car_history, for /car graph.
%%
%% Alerts:
%%   battery_low     12V at or under `low_voltage' (12.2) while parked; clears
%%                   at 0.3V over it, or when the car runs
%%   {dtc, Code}     a stored fault code (check-engine light territory)
%%   {pending, Code} a pending one; its clearing isn't news

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0, alerts/2, resolved/1]).
%% Pure, for tests.
-export([due/3, absorb/3, unreachable/3, view/1]).
%% For /car now.
-export([read_now/0]).

-define(RECOVER, 0.3).

name() -> <<"car">>.

description() ->
    <<"The car (Toyota RAV4 Hybrid) through its OBD-II dongle: 12V battery voltage, and "
      "from its last drive speed, rpm, coolant temperature, fuel level, hybrid battery "
      "charge and fault codes (check-engine light).">>.

interval() -> 30000.

%% Connect (15s), reset and setup, the support bitmaps and a dozen PIDs.
read_timeout() -> 90000.

keywords() ->
    [<<"the car">>, <<"my car">>, <<"our car">>, <<"car's">>, <<"car battery">>,
     <<"rav4">>, <<"rav 4">>, <<"toyota">>, <<"obd">>, <<"fuel">>, <<"petrol">>,
     <<"check engine">>, <<"fault code">>].

init() ->
    {ok, #{reachable => false, tried_at => 0, next_at => 0, supported => undefined,
           last => undefined, drive => undefined, dtcs => [], pending => [],
           battery_low => false}}.

read(State) ->
    case car:configured() of
        false ->
            {ok, #{configured => false}, State};
        true ->
            Now = erlang:system_time(second),
            case forced() orelse due(Now, State, heard_at()) of
                false ->
                    {ok, view(State), State};
                true ->
                    State1 = case car:session(#{supported => maps:get(supported, State)}) of
                                 {ok, Snap} ->
                                     _ = track:observe({bt, car:mac()}, {bt, up}),
                                     car_history:record(Now, Snap),
                                     absorb(Snap, Now, State);
                                 {error, Why} ->
                                     unreachable(Why, Now, State)
                             end,
                    {ok, view(State1), State1}
            end
    end.

%% Read at once, due or not: the flag is taken by the next tick, which this
%% brings forward.
-spec read_now() -> ok.
read_now() ->
    persistent_term:put({?MODULE, read_now}, true),
    try inky_sensor_server:poll_now(?MODULE) catch exit:_ -> ok end.

forced() ->
    case persistent_term:get({?MODULE, read_now}, false) of
        true -> persistent_term:erase({?MODULE, read_now});
        false -> false
    end.

%% Whether to open a session now: its time has come, or the dongle was out
%% of reach and Bluetooth has heard it since.
-spec due(integer(), map(), integer() | undefined) -> boolean().
due(Now, #{next_at := Next}, _Heard) when Now >= Next -> true;
due(_Now, #{reachable := false, tried_at := Tried}, Heard) when is_integer(Heard), Heard > Tried -> true;
due(_Now, _State, _Heard) -> false.

%% When track_bt's last scan heard the dongle, if it did.
heard_at() ->
    Mac = car:mac(),
    case track_bt:last_scan() of
        {ok, At, Rows} ->
            case lists:any(fun(#{mac := M}) -> string:lowercase(M) =:= Mac; (_) -> false end, Rows) of
                true -> At;
                false -> undefined
            end;
        {error, _} ->
            undefined
    end.

-spec absorb(car:snap(), integer(), map()) -> map().
absorb(#{voltage := V, running := Running} = Snap, Now, State) ->
    Low = setting(low_voltage, 12.2),
    BatteryLow = case Running of
                     true -> false;
                     false when V =< Low -> true;
                     false when V >= Low + ?RECOVER -> false;
                     false -> maps:get(battery_low, State)
                 end,
    Driving = case Running of
                  true -> #{drive => Snap#{at => Now},
                            dtcs => maps:get(dtcs, Snap, maps:get(dtcs, State)),
                            pending => maps:get(pending, Snap, maps:get(pending, State))};
                  false -> #{}
              end,
    Next = Now + case Running of
                     true -> setting(interval, 60);
                     false -> setting(parked_interval, 600)
                 end,
    maps:merge(State#{reachable => true, tried_at => Now, next_at => Next,
                      last => Snap#{at => Now}, battery_low => BatteryLow,
                      supported => maps:get(supported, Snap, maps:get(supported, State))},
               Driving).

-spec unreachable(term(), integer(), map()) -> map().
unreachable(Why, Now, State) ->
    State#{reachable => false, tried_at => Now, why => Why,
           next_at => Now + setting(away_interval, 1800)}.

-spec view(map()) -> map().
view(State) ->
    (maps:with([reachable, tried_at, last, drive, dtcs, pending, battery_low, why], State))#{configured => true}.

setting(Key, Default) ->
    inky_env:get([car, Key], Default).

%%--------------------------------------------------------------------
%% Alerts
%%--------------------------------------------------------------------

alerts(#{configured := false}, _State) ->
    [];
alerts(View, _State) ->
    Battery = case View of
                  #{battery_low := true, last := #{voltage := V}} ->
                      [{battery_low, iolist_to_binary(
                                       ["The car's 12V battery is down to ", volts(V),
                                        " while parked. If it keeps falling the car won't start: "
                                        "a hybrid needs it to reach READY."])}];
                  _ -> []
              end,
    Codes = [{{dtc, C}, <<"The car has a fault code: ", C/binary, ".">>} || C <- maps:get(dtcs, View, [])],
    Pending = [{{pending, C}, <<"The car has a pending fault code: ", C/binary, ".">>}
               || C <- maps:get(pending, View, [])],
    Battery ++ Codes ++ Pending.

resolved(battery_low) -> <<"The car's 12V battery has recovered.">>;
resolved({dtc, C}) -> <<"The car's fault code ", C/binary, " has cleared.">>;
resolved({pending, _}) -> silent.

%%--------------------------------------------------------------------
%% Wording
%%--------------------------------------------------------------------

format(#{configured := false}) ->
    <<"The car isn't set up: add {car, [{mac, \"...\"}]} to the inky settings (/car shows how).">>;
format(#{tried_at := 0}) ->
    <<"The car's OBD dongle hasn't been tried yet.">>;
format(#{reachable := false, why := Why} = V) ->
    iolist_to_binary(["The car's OBD dongle isn't answering (", why(Why), ")",
                      case maps:get(last, V, undefined) of
                          #{at := At} -> ["; last heard ", clock(At)];
                          _ -> ""
                      end, ". ", drive_text(V)]);
format(#{last := #{running := true, voltage := Volts} = Snap} = V) ->
    iolist_to_binary(["The car is running (12V system at ", volts(Volts), ")",
                      values_text(maps:get(values, Snap, #{})), ". ", codes_text(V)]);
format(#{last := #{voltage := Volts}} = V) ->
    iolist_to_binary(["The car is parked here, 12V battery at ", volts(Volts), ". ",
                      drive_text(V)]).

why(refused) -> "it refused the connection: pairing it once (PIN 1234) may help";
why(unreachable) -> "car away, or the dongle asleep";
why(no_bluetooth) -> "no Bluetooth adapter";
why(Other) -> io_lib:format("~0p", [Other]).

drive_text(#{drive := #{at := At} = D} = V) ->
    ["Last drive (", clock(At), ")", values_text(maps:get(values, D, #{})), ". ", codes_text(V)];
drive_text(V) ->
    codes_text(V).

codes_text(V) ->
    case {maps:get(dtcs, V, []), maps:get(pending, V, [])} of
        {[], []} -> "No fault codes.";
        {Stored, Pending} ->
            [case Stored of [] -> ""; _ -> ["Fault codes: ", lists:join(", ", Stored), "."] end,
             case Pending of [] -> ""; _ -> [" Pending: ", lists:join(", ", Pending), "."] end]
    end.

%% ": 42 km/h, 1726 rpm, coolant 83°C, fuel 63%, ...", in this order.
values_text(Values) ->
    case [T || {K, F} <- labels(), T <- [label(F, maps:get(K, Values, undefined))], T =/= ""] of
        [] -> "";
        Ts -> [": ", lists:join(", ", Ts)]
    end.

labels() ->
    [{speed, fun(S) -> [integer_to_list(S), " km/h"] end},
     {rpm, fun(R) -> [integer_to_list(R), " rpm"] end},
     {coolant, fun(C) -> ["coolant ", integer_to_list(C), "°C"] end},
     {fuel, fun(F) -> ["fuel ", integer_to_list(F), "%"] end},
     {hybrid_battery, fun(H) -> ["hybrid battery ", integer_to_list(H), "%"] end},
     {load, fun(L) -> ["engine load ", integer_to_list(L), "%"] end},
     {ambient, fun(A) -> ["outside ", integer_to_list(A), "°C"] end},
     {runtime, fun(R) -> ["running for ", inky_fmt:duration(R)] end},
     {odometer, fun(O) -> ["odometer ", integer_to_list(O), " km"] end},
     {mil, fun(true) -> "with the check-engine light on"; (false) -> "" end},
     {cleared_distance, fun(D) -> [integer_to_list(D), " km since codes were cleared"] end}].

label(_F, undefined) -> "";
label(F, V) -> F(V).

volts(V) -> io_lib:format("~.1fV", [float(V)]).

clock(At) ->
    {{_, _, _} = Date, {H, M, _}} = calendar:system_time_to_local_time(At, second),
    Day = element(calendar:day_of_the_week(Date), {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"}),
    [Day, " ", io_lib:format("~2..0b:~2..0b", [H, M])].
