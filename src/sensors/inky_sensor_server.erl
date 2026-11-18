-module(inky_sensor_server).
-behaviour(gen_server).

%% Generic host process for an inky_sensor callback module. One of these
%% runs per sensor, registered under the callback module's own name, so a
%% sensor module itself only has to implement init/read/format.
%%
%% It owns the poll timer, the cached last-good reading and its age, a
%% consecutive-failure count, and alert edge detection (alert_edges).
%%
%% The keys of the active alerts are saved to data/alerts/<module>.term
%% whenever they change, and read back at start, so a restart (a deploy, a
%% crash) doesn't announce again what the user has already heard. Restored
%% keys are held for up to ?RESTORE_GRACE, until the sensor reports them
%% again; see alert_edges.

-export([start_link/1, start_link/2, read/1, info/1, poll_now/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_continue/2, handle_info/2, terminate/2]).

-define(DEFAULT_READ_TIMEOUT, 5000).

%% How long alerts saved before a restart are held for the sensor to report
%% again. Long enough for the car's next session; an alert that recurs in
%% this time with the same key (the dryer finishing again) isn't announced.
-define(RESTORE_GRACE, 6 * 3600 * 1000).

%% Log a failing sensor once on the way down and once on the way back up,
%% rather than on every poll -- a sensor whose hardware is missing polls
%% forever and would otherwise flood the console.
-define(FAILURE_LOG_EVERY, 20).

-record(state, {mod,
                name,
                interval,
                sensor_state,
                reading,            %% last good reading, or undefined
                read_at,            %% monotonic ms of last good reading
                failures = 0,       %% consecutive failed reads
                last_error,
                last_error_at,      %% system time (s) of the last failed read
                total_failures = 0, %% failed reads since this server started
                alerts = [],        %% keys of currently-active alerts
                restored = [],      %% keys saved before a restart, not reported again yet
                restored_until,     %% monotonic ms when they stop being held
                alert_file}).       %% where the keys are saved

%% --- API ---

start_link(Mod) ->
    start_link(Mod, #{}).

%% Opts: alert_dir (default data/alerts), for tests.
start_link(Mod, Opts) ->
    gen_server:start_link({local, Mod}, ?MODULE, {Mod, Opts}, []).

%% Cached reading, rendered. Never blocks on the underlying I/O.
-spec read(module()) -> map().
read(Mod) ->
    try
        gen_server:call(Mod, read, 5000)
    catch
        exit:{noproc, _} -> #{name => atom_to_binary(Mod), error => not_running};
        exit:{timeout, _} -> #{name => atom_to_binary(Mod), error => busy}
    end.

%% Raw reading plus bookkeeping, for debugging from the shell.
info(Mod) ->
    gen_server:call(Mod, info, 5000).

poll_now(Mod) ->
    gen_server:cast(Mod, poll).

%% --- Callbacks ---

init({Mod, Opts}) ->
    case Mod:init() of
        {ok, SensorState} ->
            Dir = maps:get(alert_dir, Opts, filename:join(track:data_dir(), "alerts")),
            File = filename:join(Dir, atom_to_list(Mod) ++ ".term"),
            State = #state{mod = Mod,
                           name = Mod:name(),
                           interval = Mod:interval(),
                           sensor_state = SensorState,
                           restored = saved_alerts(File),
                           restored_until = erlang:monotonic_time(millisecond) + ?RESTORE_GRACE,
                           alert_file = File},
            {ok, State, {continue, poll}};
        {error, Reason} ->
            {stop, {sensor_init_failed, Mod, Reason}}
    end.

handle_continue(poll, State) ->
    {noreply, poll(State)}.

handle_call(read, _From, State) ->
    {reply, rendered(State), State};
handle_call(info, _From, State) ->
    {reply, #{name => State#state.name,
              module => State#state.mod,
              reading => State#state.reading,
              age_ms => age_ms(State),
              failures => State#state.failures,
              last_error => State#state.last_error,
              last_error_at => State#state.last_error_at,
              total_failures => State#state.total_failures,
              alerts => State#state.alerts,
              restored => State#state.restored}, State};
handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(poll, State) ->
    {noreply, poll(State)};
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(poll, State) ->
    {noreply, poll(State)};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

%% --- Internal ---

poll(State) ->
    NewState = apply_read(State, do_read(State)),
    erlang:send_after(NewState#state.interval, self(), poll),
    NewState.

apply_read(State, {ok, Reading, SensorState}) ->
    case State#state.failures of
        0 -> ok;
        N -> io:format("SENSOR ~s: recovered after ~p failed reads~n",
                       [State#state.name, N])
    end,
    S1 = State#state{sensor_state = SensorState,
                     reading = Reading,
                     read_at = erlang:monotonic_time(millisecond),
                     failures = 0,
                     last_error = undefined},
    check_alerts(S1, Reading);
apply_read(State, {error, Reason}) ->
    Failures = State#state.failures + 1,
    %% The start of a streak goes to crash_log, for /crashes.
    case Failures of
        1 -> crash_log:record(<<"read_failed">>, inky_sensor_sup, State#state.mod, Reason);
        _ -> ok
    end,
    case Failures rem ?FAILURE_LOG_EVERY of
        1 -> io:format("SENSOR ~s: read failed (~p consecutive): ~p~n",
                       [State#state.name, Failures, Reason]);
        _ -> ok
    end,
    State#state{failures = Failures, last_error = Reason,
                last_error_at = erlang:system_time(second),
                total_failures = State#state.total_failures + 1};
apply_read(State, Other) ->
    apply_read(State, {error, {bad_read_return, Other}}).

%% Run the sensor's read/1 in a throwaway process under a hard timeout, so
%% a wedged device or a hung os:cmd/1 costs one bounded stall rather than
%% permanently blocking this server.
do_read(#state{mod = Mod, sensor_state = SensorState}) ->
    Timeout = read_timeout(Mod),
    case inky_task:run(fun() -> Mod:read(SensorState) end, Timeout) of
        {ok, Result} -> Result;
        {error, timeout} -> {error, {timeout, Timeout}};
        {error, {crashed, Reason}} -> {error, {sensor_crashed, Reason}}
    end.

read_timeout(Mod) ->
    case erlang:function_exported(Mod, read_timeout, 0) of
        true -> Mod:read_timeout();
        false -> ?DEFAULT_READ_TIMEOUT
    end.

%% Only alert on transitions: newly-true conditions are announced, and
%% conditions that stopped being true are marked resolved (alert_edges).
check_alerts(#state{mod = Mod} = State, Reading) ->
    case erlang:function_exported(Mod, alerts, 2) of
        false -> State;
        true ->
            Active = Mod:alerts(Reading, State#state.sensor_state),
            Was = State#state.alerts,
            Held = case erlang:monotonic_time(millisecond) < State#state.restored_until of
                       true -> State#state.restored;
                       false -> []
                   end,
            {Announce, Resolved, Keys, Still} = alert_edges:changes(Active, Was, Held),
            [notify(State#state.name, Msg) || Msg <- Announce],
            [notify(State#state.name, Text)
             || K <- Resolved, Text <- [resolved_text(Mod, K)], Text =/= silent],
            %% Held keys stay on disk, so a second restart holds them too.
            Saved = lists:usort(Was ++ State#state.restored),
            Now = lists:usort(Keys ++ Still),
            Now =:= Saved orelse save_alerts(State#state.alert_file, Now),
            State#state{alerts = Keys, restored = Still}
    end.

%% A missing or unreadable file is no alerts: the worst it costs is hearing
%% one again.
saved_alerts(File) ->
    case file:consult(File) of
        {ok, [Keys]} when is_list(Keys) -> Keys;
        _ -> []
    end.

%% Via a temp file and rename, so a crash mid-write can't leave half a term.
save_alerts(File, Keys) ->
    Tmp = File ++ ".tmp",
    Result = case filelib:ensure_dir(File) of
                 ok ->
                     case file:write_file(Tmp, io_lib:format("~p.~n", [Keys])) of
                         ok -> file:rename(Tmp, File);
                         E -> E
                     end;
                 E -> E
             end,
    Result =:= ok orelse io:format("SENSOR: can't save alerts to ~s: ~p~n", [File, Result]).

resolved_text(Mod, Key) ->
    case erlang:function_exported(Mod, resolved, 1) of
        true -> Mod:resolved(Key);
        false -> iolist_to_binary(io_lib:format("resolved: ~p", [Key]))
    end.

notify(SensorName, Message) ->
    Text = iolist_to_binary([$[, SensorName, "] ", Message]),
    io:format("SENSOR ALERT: ~s~n", [Text]),
    case whereis(message_user) of
        undefined -> ok;
        _ -> message_user:send(Text, ["alert (", SensorName, ")"])
    end,
    speech:announce(alert, Message).

rendered(#state{reading = undefined} = State) ->
    #{name => State#state.name,
      error => case State#state.last_error of
                   undefined -> no_reading_yet;
                   Reason -> Reason
               end};
rendered(#state{mod = Mod, reading = Reading} = State) ->
    Base = #{name => State#state.name,
             text => Mod:format(Reading),
             age_ms => age_ms(State)},
    case State#state.failures of
        0 -> Base;
        N -> Base#{stale => N, last_error => State#state.last_error}
    end.

age_ms(#state{read_at = undefined}) -> undefined;
age_ms(#state{read_at = T}) -> erlang:monotonic_time(millisecond) - T.
