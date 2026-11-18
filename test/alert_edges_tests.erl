-module(alert_edges_tests).

%% Which alerts a sensor announces (alert_edges), and that inky_sensor_server
%% keeps them across a restart. For the second, this module is the sensor:
%% its alerts are whatever the test put in its ETS table.

-include_lib("eunit/include/eunit.hrl").

-export([name/0, interval/0, init/0, read/1, format/1, alerts/2]).

c(Active, Was, Restored) -> alert_edges:changes(Active, Was, Restored).

starts_are_announced_test() ->
    ?assertEqual({[<<"low">>], [], [low], []}, c([{low, <<"low">>}], [], [])).

holding_is_quiet_test() ->
    ?assertEqual({[], [], [low], []}, c([{low, <<"low">>}], [low], [])).

ending_is_resolved_test() ->
    ?assertEqual({[], [low], [], []}, c([], [low], [])).

%% After a restart: what the user already heard isn't said again, and a
%% restored alert the sensor doesn't report (yet) is held, never resolved.
restored_is_not_announced_again_test() ->
    ?assertEqual({[], [], [low], []}, c([{low, <<"low">>}], [], [low])),
    ?assertEqual({[<<"code">>], [], [low, {dtc, <<"P0420">>}], []},
                 c([{low, <<"low">>}, {{dtc, <<"P0420">>}, <<"code">>}], [], [low])),
    ?assertEqual({[], [], [], [low]}, c([], [], [low])),
    %% Reported again later: back to normal, so its end is heard.
    ?assertEqual({[], [], [low], []}, c([{low, <<"low">>}], [], [low])),
    ?assertEqual({[], [low], [], []}, c([], [low], [])).

%% --- the server ---

name() -> <<"test">>.
interval() -> 3600000.
init() -> {ok, none}.
read(St) -> {ok, ets:lookup_element(?MODULE, active, 2), St}.
format(_) -> <<>>.
alerts(Active, _St) -> Active.

server_test_() ->
    {setup,
     fun() ->
             Dir = string:trim(os:cmd("mktemp -d")),
             ets:new(?MODULE, [named_table, public]),
             Dir
     end,
     fun(Dir) -> ets:delete(?MODULE), os:cmd("rm -rf " ++ Dir) end,
     fun(Dir) ->
             File = filename:join(Dir, "alert_edges_tests.term"),
             Run = fun(Active) ->
                           ets:insert(?MODULE, {active, Active}),
                           {ok, Pid} = inky_sensor_server:start_link(?MODULE, #{alert_dir => Dir}),
                           unlink(Pid),
                           Info = inky_sensor_server:info(?MODULE),
                           gen_server:stop(Pid),
                           Info
                   end,
             [fun() ->
                      %% First run: the alert is new, and saved.
                      I1 = Run([{low, <<"low">>}]),
                      ?assertEqual([low], maps:get(alerts, I1)),
                      ?assertEqual({ok, [[low]]}, file:consult(File)),
                      %% After a restart it's restored, still active, kept.
                      I2 = Run([{low, <<"low">>}, {{dtc, <<"P0420">>}, <<"code">>}]),
                      ?assertEqual([low, {dtc, <<"P0420">>}], maps:get(alerts, I2)),
                      ?assertEqual([], maps:get(restored, I2)),
                      ?assertEqual({ok, [[low, {dtc, <<"P0420">>}]]}, file:consult(File)),
                      %% Not reported by the next start: held, and kept on disk.
                      I3 = Run([]),
                      ?assertEqual([], maps:get(alerts, I3)),
                      ?assertEqual([low, {dtc, <<"P0420">>}], maps:get(restored, I3)),
                      ?assertEqual({ok, [[low, {dtc, <<"P0420">>}]]}, file:consult(File)),
                      %% One reported again joins the active ones; the file is the same.
                      I4 = Run([{low, <<"low">>}]),
                      ?assertEqual([low], maps:get(alerts, I4)),
                      ?assertEqual([{dtc, <<"P0420">>}], maps:get(restored, I4)),
                      ?assertEqual({ok, [[low, {dtc, <<"P0420">>}]]}, file:consult(File))
              end]
     end}.
