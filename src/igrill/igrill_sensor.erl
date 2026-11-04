-module(igrill_sensor).

%% The iGrill thermometer ("grill"): each probe's temperature and target,
%% and the battery, through igrill. Off or out of range is a reading, not a
%% failure: that is where the iGrill spends most of its life.
%%
%% Targets are the device's own (its probe thresholds), so the Weber app,
%% the iGrill's beeper and /grill share one target per probe.
%%
%% Alerts, from what the state carries across readings:
%%   {done, P}        probe P reached its target. Kept until the probe is
%%                    unplugged or the target changes, not until it cools
%%                    below it, so a temperature on the line says it once.
%%   {unplugged, P}   a probe still short of its target was unplugged.
%%   gone             the iGrill went away while a probe was still short of
%%                    its target; "back" when it returns.
%%   battery_low      under low_battery (15%); clears 5 points above.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0, alerts/2, resolved/1]).
%% Pure, for tests.
-export([step/3]).

-define(BATTERY_LOW, 15).

name() -> <<"grill">>.

description() ->
    <<"The iGrill Bluetooth meat thermometer: each probe's temperature and target "
      "temperature, and its battery.">>.

interval() -> inky_env:get([igrill, interval], 30000).

%% A connect (20s), service discovery and the handshake, then the reads.
read_timeout() -> 45000.

keywords() ->
    [<<"grill">>, <<"igrill">>, <<"bbq">>, <<"barbecue">>, <<"probe">>, <<"thermometer">>,
     <<"roast">>, <<"meat">>, <<"smoker">>].

init() ->
    {ok, #{last => undefined,         %% {At, Reading}: last connected reading
           reached => #{},            %% Probe => Target it reached
           cooking => [],             %% [{Probe, Temp, Target}] short of target
           unplugged => [],           %% those of `cooking' unplugged just now
           battery_low => false}}.

read(State) ->
    case igrill:read() of
        {ok, R} ->
            Reading = R#{connected => true},
            {ok, Reading, step(Reading, erlang:system_time(second), State)};
        {error, not_configured} ->
            {ok, #{configured => false}, State};
        {error, Why} when Why =:= not_seen; Why =:= unreachable ->
            Reading = #{connected => false, last => maps:get(last, State)},
            {ok, Reading, step(Reading, erlang:system_time(second), State)};
        {error, _} = E ->
            E
    end.

%% Fold a reading into the state the alerts are made from.
step(#{connected := true, probes := Probes, battery := Battery} = R, Now, State) ->
    Reached = maps:from_list(
                [{P, Target} || #{probe := P, temp := T, target := Target} <- Probes,
                                is_integer(T), is_integer(Target),
                                T >= Target orelse maps:get(P, maps:get(reached, State), x) =:= Target]),
    Cooking = [{P, T, Target} || #{probe := P, temp := T, target := Target} <- Probes,
                                 is_integer(T), is_integer(Target), not is_map_key(P, Reached)],
    Unplugged = [C || {P, _, _} = C <- maps:get(cooking, State),
                      #{probe := P2, temp := undefined} <- Probes, P2 =:= P],
    Low = case {Battery, maps:get(battery_low, State)} of
              {undefined, Was} -> Was;
              {B, false} -> B < low_battery();
              {B, true} -> B < low_battery() + 5
          end,
    State#{last => {Now, R}, reached => Reached, cooking => Cooking, unplugged => Unplugged,
           battery_low => Low};
step(#{connected := false}, _Now, State) ->
    State#{unplugged => []}.

low_battery() -> inky_env:get([igrill, low_battery], ?BATTERY_LOW).

alerts(#{configured := false}, _State) ->
    [];
alerts(Reading, #{last := Last} = State) ->
    {Unit, Single} = case Last of
                         {_, #{unit := U, probes := Ps}} -> {U, length(Ps) =:= 1};
                         undefined -> {c, true}
                     end,
    Probe = fun(P) -> string:titlecase(text(probe_name(P, Single))) end,
    Connected = maps:get(connected, Reading),
    [{{done, P}, text([Probe(P), " has reached its ", deg(T, Unit), " target."])}
     || Connected, {P, T} <- maps:to_list(maps:get(reached, State))]
    ++ [{{unplugged, P}, text([Probe(P), " was unplugged at ", deg(T, Unit), ", short of its ",
                               deg(Target, Unit), " target."])}
        || {P, T, Target} <- maps:get(unplugged, State)]
    ++ [{gone, text(["Lost the iGrill mid-cook: ",
                     lists:join(", ", [[probe_name(P, Single), " was at ", deg(T, Unit), " of ",
                                        deg(Target, Unit)]
                                       || {P, T, Target} <- maps:get(cooking, State)]),
                     ". Is it on and in range?"])}
        || not Connected, maps:get(cooking, State) =/= []]
    ++ [{battery_low, text(["The iGrill's battery is down to ", integer_to_list(B), "%."])}
        || maps:get(battery_low, State), {_, #{battery := B}} <- [Last], is_integer(B)].

resolved(gone) -> <<"The iGrill is back.">>;
resolved(_) -> silent.

format(#{configured := false}) ->
    <<"The iGrill isn't set up: add {igrill, [{mac, \"...\"}]} to the inky settings "
      "(/grill shows how).">>;
format(#{connected := true, probes := Probes, unit := Unit} = R) ->
    Single = length(Probes) =:= 1,
    text([maps:get(name, R, <<"iGrill">>), ": ",
          lists:join("; ", [probe_text(P, Single, Unit) || P <- Probes]),
          case maps:get(battery, R) of
              undefined -> "";
              B -> ["; battery ", integer_to_list(B), "%"]
          end, "."]);
format(#{connected := false, last := Last}) ->
    text(["The iGrill is off or out of range",
          case Last of
              undefined -> "";
              {At, #{probes := Probes, unit := Unit}} ->
                  Single = length(Probes) =:= 1,
                  [" (last seen ", clock(At), ": ",
                   lists:join("; ", [probe_text(P, Single, Unit) || P <- Probes]), ")"]
          end, "."]).

probe_text(#{probe := P, temp := undefined} = Pr, Single, Unit) ->
    [probe_name(P, Single), " unplugged", target_text(Pr, Unit)];
probe_text(#{probe := P, temp := T} = Pr, Single, Unit) ->
    [probe_name(P, Single), " ", deg(T, Unit), target_text(Pr, Unit)].

target_text(#{target := undefined}, _Unit) -> "";
target_text(#{temp := T, target := Target}, Unit) when is_integer(T), T < Target ->
    [", target ", deg(Target, Unit), " (", integer_to_list(Target - T), [176], " to go)"];
target_text(#{temp := T, target := Target}, Unit) when is_integer(T) ->
    [", target ", deg(Target, Unit), " reached"];
target_text(#{target := Target}, Unit) ->
    [", target ", deg(Target, Unit)].

probe_name(_P, true) -> "the probe";
probe_name(P, false) -> ["probe ", integer_to_list(P)].

%% "14:02", local time.
clock(At) ->
    {_, {H, M, _}} = calendar:system_time_to_local_time(At, second),
    io_lib:format("~2..0b:~2..0b", [H, M]).

deg(T, c) -> [integer_to_list(T), [176], "C"];
deg(T, f) -> [integer_to_list(T), [176], "F"].

text(IoData) -> unicode:characters_to_binary(IoData).
