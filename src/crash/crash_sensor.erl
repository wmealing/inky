-module(crash_sensor).
-behaviour(inky_sensor).

%% Says so when a process is crash-looping: crash_log's last hour, counted
%% per process. An alert starts when one has gone down `alert_count' times
%% in the hour (3 by default) and ends once it's under that again, and a
%% supervisor that gave up restarting a child is said once. Sensor read
%% failures aren't counted here; each sensor has its own alerts.
%%
%% Configure under the inky app env, all keys optional:
%%   {crash_sensor, [{interval, 60000}, {alert_count, 3}]}

-export([name/0, description/0, interval/0, keywords/0, init/0, read/1,
         format/1, alerts/2, resolved/1]).
%% Pure, for tests.
-export([summary/2]).

-define(WINDOW, 3600).

name() -> <<"crashes">>.

description() ->
    <<"How many times inky's own processes crashed and were restarted in the last hour. "
      "/crashes has the picture over days.">>.

interval() -> cfg(interval, 60000).

keywords() ->
    [<<"crash">>, <<"crashes">>, <<"crashed">>, <<"crashing">>, <<"restarts">>,
     <<"restarted">>, <<"supervisor">>].

init() -> {ok, undefined}.

read(St) ->
    Now = erlang:system_time(second),
    {ok, summary(crash_log:read(), Now), St}.

%% The last hour's crashes per process, most first, and the supervisors that gave up.
-spec summary([crash_log:entry()], integer()) -> map().
summary(Entries, Now) ->
    Hour = [E || E <- crash_log:since(Entries, Now - ?WINDOW), crash_log:is_crash(E)],
    #{at => Now,
      by_child => crash_log:by_child(Hour),
      gave_up => [{C, S} || #{kind := <<"gave_up">>, child := C, sup := S} <- Hour]}.

format(#{by_child := []}) ->
    <<"No process crashed in the last hour.">>;
format(#{at := Now, by_child := Rows}) ->
    Lines = [io_lib:format("~ts (under ~ts): ~b in the last hour, last ~ts ago: ~ts",
                           [C, S, N, inky_fmt:duration(Now - At), R])
             || {C, S, N, #{at := At, reason := R}} <- Rows],
    unicode:characters_to_binary(lists:join($\n, Lines)).

alerts(#{by_child := Rows, gave_up := GaveUp}, _St) ->
    Limit = cfg(alert_count, 3),
    [{{crashing, C},
      unicode:characters_to_binary(
        io_lib:format("~ts has crashed ~b times in the last hour (last: ~ts). /crashes for more.",
                      [C, N, R]))}
     || {C, _S, N, #{reason := R}} <- Rows, N >= Limit]
        ++ [{{gave_up, C, S},
             unicode:characters_to_binary(
               io_lib:format("~ts gave up restarting ~ts (it crashed too often) and stopped itself.", [S, C]))}
            || {C, S} <- lists:usort(GaveUp)].

resolved({crashing, C}) ->
    unicode:characters_to_binary([C, " has stopped crash-looping."]);
resolved(_) ->
    silent.

cfg(Key, Default) ->
    inky_env:get([crash_sensor, Key], Default).
