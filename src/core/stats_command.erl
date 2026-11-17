-module(stats_command).

%% /stats: how the NUC and inky are doing, in one message: host_sensor's
%% reading (uptime, load, memory, disk), whether each of inky's processes
%% is up, and the last 2 days of crashes as /crashes counts them. Answered
%% in inky:routes/0 before the model. The wording is stats_report (Gleam,
%% gleam/src/stats_report.gleam); this gathers the parts.

-export([handle/2]).

-define(DAYS, 2).
%% As in /crashes: crash_sensor is the watcher, not something watched.
-define(HIDDEN, [<<"crash_sensor">>]).

handle(Text, _Ctx) ->
    case slash_command:parse(Text, [<<"/stats">>, <<"/stat">>]) of
        {ok, bare} -> {reply_pre, stats_report:report(host(), crash_command:status(), crashes())};
        _ -> pass
    end.

%% host_sensor's cached reading, so this never waits on the hardware.
host() ->
    case inky_sensor_server:read(host_sensor) of
        #{text := T} -> {ok, iolist_to_binary(T)};
        #{error := Why} -> {error, iolist_to_binary(io_lib:format("~0p", [Why]))}
    end.

crashes() ->
    To = erlang:system_time(second),
    Entries = [E || #{child := C} = E <- crash_log:read(), not lists:member(C, ?HIDDEN)],
    crash_chart:caption(Entries, To - ?DAYS * 86400, To).
