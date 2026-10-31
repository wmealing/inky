-module(track_sensor).

%% Health of the tracking pipeline -- not where anything is (that's
%% track_tool), but whether the machinery that works it out is alive: the
%% store, the engine, each source, how much is arriving and how much of it is
%% for identifiers nobody configured.

-behaviour(inky_sensor).

-include("track.hrl").

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0, alerts/2]).

-define(DEFAULT_INTERVAL, 60000).
-define(DEFAULT_STAY_ALERT_MB, 1536).   %% DETS tops out at 2GB
-define(LAN_FAIL_ALERT, 3).

name() -> <<"tracking">>.

description() ->
    <<"Health of device tracking: whether the store, engine and sources are "
      "running, observations received, unknown identifiers, history size.">>.

interval() -> ?DEFAULT_INTERVAL.

read_timeout() -> 10000.

keywords() ->
    [<<"tracking">>, <<"tracker">>, <<"presence">>].

init() -> {ok, undefined}.

%% Each piece gathered defensively: track_sup and inky_sensor_sup are
%% siblings, and any track child may be mid-restart at poll time.
read(State) ->
    Reading = #{store_up => track_store:available(),
                store => safe(fun track_store:stats/0),
                engine_up => is_pid(whereis(track_engine)),
                engine => safe(fun track_engine:stats/0),
                sources => [{M, M:name(), source_stats(M)} || M <- track_source_sup:sources()],
                running => track_source_sup:running(),
                presences => safe(fun track_store:presences/0)},
    {ok, Reading, State}.

source_stats(M) ->
    case erlang:function_exported(M, stats, 0) of
        true -> safe(fun M:stats/0);
        false -> #{}
    end.

safe(F) ->
    try F()
    catch C:E -> #{error => {C, E}}
    end.

%%--------------------------------------------------------------------

format(R) ->
    Lines = [store_line(R), engine_line(R), presence_line(R)]
            ++ [source_line(S, maps:get(running, R, [])) || S <- maps:get(sources, R, [])]
            ++ [unknown_line(R)],
    iolist_to_binary(lists:join(<<"\n">>, [L || L <- Lines, L =/= skip])).

store_line(#{store_up := false}) ->
    <<"store: NOT AVAILABLE">>;
store_line(#{store := #{sizes := Sizes} = St}) ->
    Devices = maps:get(track_device, Sizes, 0),
    Stays = maps:get(track_stay, Sizes, 0),
    io_lib:format("store: ~p devices, ~p stays (~s on disk)",
                  [Devices, Stays, inky_fmt:bytes(maps:get(stay_file_bytes, St, undefined))]);
store_line(_) ->
    skip.

engine_line(#{engine_up := false}) ->
    <<"engine: NOT RUNNING">>;
engine_line(#{engine := #{observed := O, unknown := U, transitions := T} = E}) ->
    Raw = case maps:get(raw_log, E, false) of
              true -> "on";
              false -> "OFF"
          end,
    #{sources := Src, max_devices := Max} = track:discovery(),
    io_lib:format("engine: ~p observations (~p for unknown identifiers), ~p transitions; "
                  "raw log ~s; discovery ~p: ~p of max ~p devices found",
                  [O, U, T, Raw, Src, track_store:discovered_count(), Max]);
engine_line(_) ->
    skip.

presence_line(#{presences := Ps}) when is_list(Ps), Ps =/= [] ->
    Counts = lists:foldl(fun(P, Acc) ->
                                 maps:update_with(macro_label(P#track_presence.macro),
                                                  fun(N) -> N + 1 end, 1, Acc)
                         end, #{}, Ps),
    ["devices: ", lists:join(", ", [io_lib:format("~p ~s", [N, K])
                                    || {K, N} <- lists:sort(maps:to_list(Counts))])];
presence_line(_) ->
    skip.

macro_label({zone, Z}) -> ["zone ", Z];
macro_label(A) -> atom_to_list(A).

source_line({Mod, Name, Stats}, Running) ->
    Up = case lists:member(Mod, Running) of
             true -> "";
             false -> " NOT RUNNING"
         end,
    [Name, Up, ": ", source_detail(Name, Stats)].

source_detail(<<"lan">>, #{polls := P, failures := F, up := Up, last_poll := Last} = St) ->
    io_lib:format("~p polls, swept ~p addresses, ~p hosts live, ~p identifiers reported up, "
                  "last good poll ~s, ~p consecutive failures",
                  [P, maps:get(swept, St, 0), maps:get(live, St, 0), Up, ago(Last), F]);
source_detail(<<"bt">>, #{polls := P, failures := F, up := Up, last_poll := Last} = St) ->
    io_lib:format("~p polls, ~p devices heard, ~p identifiers reported up, "
                  "last good poll ~s, ~p consecutive failures",
                  [P, maps:get(heard, St, 0), Up, ago(Last), F]);
source_detail(<<"erl">>, #{accepted := A, rejected := Rej, by_node := Nodes}) ->
    io_lib:format("~p accepted, ~p rejected, from ~p",
                  [A, lists:sum(maps:values(Rej)), maps:keys(Nodes)]);
source_detail(_, #{error := E}) ->
    io_lib:format("unavailable (~p)", [E]);
source_detail(_, Stats) ->
    io_lib:format("~p", [Stats]).

%% The useful one when setting up: things the scanners see that aren't in
%% config yet -- the place to find a Tile's BLE id.
unknown_line(#{engine := #{top_unknown := [_ | _] = Top}}) ->
    ["unknown identifiers seen: ",
     lists:join(", ", [io_lib:format("~p x~p", [I, C]) || {I, C, _} <- Top])];
unknown_line(_) ->
    skip.

ago(undefined) -> "never";
ago(T) -> [inky_fmt:duration(erlang:system_time(second) - T), " ago"].

%%--------------------------------------------------------------------

alerts(R, _State) ->
    [{store_down, <<"tracking store is unavailable - locations are not being recorded">>}
     || maps:get(store_up, R, true) =:= false]
    ++ [{engine_down, <<"tracking engine is not running">>}
        || maps:get(engine_up, R, true) =:= false]
    ++ [{{source_down, Name}, <<"tracking source ", Name/binary, " is not running">>}
        || {Mod, Name, _} <- maps:get(sources, R, []),
           not lists:member(Mod, maps:get(running, R, []))]
    ++ lan_alerts(R)
    ++ discovery_alerts(R)
    ++ size_alerts(R).

%% Hitting the cap usually means something is generating identifiers (a
%% source with discovery on that sees rotating addresses), not a big house.
discovery_alerts(#{engine := #{limit_hits := N}}) when is_integer(N), N > 0 ->
    #{max_devices := Max} = track:discovery(),
    [{discovery_limit,
      iolist_to_binary(io_lib:format("device discovery has hit max_devices (~p); "
                                     "new devices are being ignored", [Max]))}];
discovery_alerts(_) ->
    [].

lan_alerts(R) ->
    [{lan_failing, iolist_to_binary(io_lib:format("LAN scan has failed ~p times in a row", [F]))}
     || {_, <<"lan">>, #{failures := F}} <- maps:get(sources, R, []), F >= ?LAN_FAIL_ALERT]
    ++ [{bt_failing, iolist_to_binary(io_lib:format("Bluetooth scan has failed ~p times in a row: ~p",
                                                   [F, E]))}
        || {_, <<"bt">>, #{failures := F, last_error := E}} <- maps:get(sources, R, []),
           F >= ?LAN_FAIL_ALERT].

size_alerts(#{store := #{stay_file_bytes := Bytes}}) when is_integer(Bytes) ->
    Mb = proplists:get_value(stay_size_alert_mb, track:cfg(retention, []), ?DEFAULT_STAY_ALERT_MB),
    [{stay_size, <<"tracking history is ", (inky_fmt:bytes(Bytes))/binary,
                   " - its DETS file cannot grow past 2G">>}
     || Bytes > Mb * 1024 * 1024];
size_alerts(_) ->
    [].
