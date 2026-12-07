-module(samsung_sensor).

%% Samsung washers and dryers on the SmartThings account: whether each is
%% running, what phase it is in, when it will be done, and whether remote
%% control is on (Samsung refuses remote starts without it). Says so in the
%% chat when a cycle starts and when it finishes.
%%
%% Without a token it still runs, reporting that it isn't configured, so a
%% host without SmartThings doesn't crash-loop the sensor.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0, alerts/2, resolved/1]).
-ifdef(TEST).
-export([finished/3, started/3, observe/2, device_line/2]).
-endif.

%% The device list barely changes, so it's fetched again only this often.
-define(RELIST_MS, 600000).

name() -> <<"appliances">>.

description() ->
    <<"Samsung washer and dryer (SmartThings): running or stopped, current "
      "phase, finish time, whether remote control is enabled.">>.

interval() ->
    inky_env:get([smartthings, interval], 60000).

%% One call for the list, one per appliance, each capped at 8s.
read_timeout() -> 30000.

keywords() ->
    [<<"dryer">>, <<"washer">>, <<"washing">>, <<"laundry">>, <<"appliance">>,
     <<"samsung">>, <<"clothes">>].

init() ->
    {ok, #{devices => [], listed_at => undefined, last => #{},
           finished => #{}, started => #{}}}.

read(State) ->
    case smartthings:configured() of
        false ->
            {ok, #{configured => false}, State};
        true ->
            case devices(State) of
                {ok, Devices, State1} ->
                    Statuses = [{D, smartthings:status(maps:get(id, D))} || D <- Devices],
                    {Readings, State2} = lists:mapfoldl(fun observe/2, State1, Statuses),
                    {ok, #{configured => true, devices => Readings}, State2};
                {error, _} = Err ->
                    Err
            end
    end.

devices(#{listed_at := At, devices := Ds} = State) ->
    Now = erlang:monotonic_time(millisecond),
    case At =/= undefined andalso Now - At < ?RELIST_MS of
        true ->
            {ok, Ds, State};
        false ->
            case smartthings:devices() of
                {ok, All} ->
                    Laundry = [D || #{kind := K} = D <- All, K =/= other],
                    {ok, Laundry, State#{devices => Laundry, listed_at => Now}};
                {error, _} = Err ->
                    Err
            end
    end.

observe({#{id := Id} = D, {ok, Status}},
        #{last := Last, finished := Fin, started := Run} = State) ->
    Prev = maps:get(Id, Last, undefined),
    Machine = maps:get(machine_state, Status, undefined),
    Done = finished(Prev, Machine, maps:get(Id, Fin, false)),
    Begun = started(Prev, Machine, maps:get(Id, Run, false)),
    {D#{status => Status, finished => Done, started => Begun},
     State#{last => Last#{Id => Machine},
            finished => Fin#{Id => Done},
            started => Run#{Id => Begun}}};
%% A failed status read keeps what was known: dropping the flags would end
%% the device's alert quietly, and the next good read would announce it
%% again ("Dryer has finished." after every network blip).
observe({#{id := Id} = D, {error, Reason}},
        #{finished := Fin, started := Run} = State) ->
    {D#{error => Reason, finished => maps:get(Id, Fin, false),
        started => maps:get(Id, Run, false)}, State}.

%% Whether to say a cycle has finished: it was running at the last poll and
%% has now stopped. It stays true, so the alert stays active and isn't
%% repeated, until the machine runs again. A pause isn't a finish, and
%% neither is finding it already stopped when inky starts.
finished(<<"run">>, <<"stop">>, _) -> true;
finished(_, <<"run">>, _) -> false;
finished(_, _, Was) -> Was.

%% The mirror of finished/3: it was not running at the last poll and is now.
%% Like finished it stays true for the rest of the run, so the alert fires
%% once; and a machine found already running when inky starts (no prior
%% sample, Prev = undefined) isn't announced, falling through to Was = false.
started(<<"stop">>, <<"run">>, _) -> true;
started(<<"pause">>, <<"run">>, _) -> true;
started(_, <<"run">>, Was) -> Was;
started(_, _, _) -> false.

alerts(#{devices := Devices}, _State) ->
    [{{started, Id}, <<Label/binary, " has started.">>}
     || #{id := Id, label := Label, started := true} <- Devices]
    ++
    [{{finished, Id}, <<Label/binary, " has finished.">>}
     || #{id := Id, label := Label, finished := true} <- Devices];
alerts(_, _State) ->
    [].

resolved({started, _}) -> silent;
resolved({finished, _}) -> silent.

%%--------------------------------------------------------------------

format(#{configured := false}) ->
    <<"SmartThings isn't set up: add {smartthings, [{token, <<\"...\">>}]} to the inky "
      "app env in sys.config.">>;
format(#{devices := []}) ->
    <<"No Samsung washer or dryer found on the SmartThings account.">>;
format(#{devices := Devices}) ->
    Now = erlang:system_time(second),
    iolist_to_binary(lists:join(<<"\n">>, [device_line(D, Now) || D <- Devices])).

device_line(#{label := Label, error := Reason}, _Now) ->
    io_lib:format("~ts: couldn't read status (~ts)", [Label, reason(Reason)]);
device_line(#{label := Label, kind := Kind, status := S}, Now) ->
    Machine = maps:get(machine_state, S, undefined),
    Parts = [state_word(Machine),
             job(maps:get(job_state, S, undefined)),
             case Machine of
                 <<"run">> -> done_at(maps:get(completion_time, S, undefined), Now);
                 _ -> skip
             end,
             remote(maps:get(remote_control, S, undefined))],
    io_lib:format("~ts (~s): ~ts", [Label, Kind, lists:join(", ", [P || P <- Parts, P =/= skip])]).

state_word(<<"run">>) -> "running";
state_word(<<"pause">>) -> "paused";
state_word(<<"stop">>) -> "stopped";
state_word(undefined) -> "state unknown";
state_word(Other) -> Other.

job(undefined) -> skip;
job(<<"none">>) -> skip;
job(Job) -> Job.

%% "done about 14:35 (23 min left)".
done_at(undefined, _Now) ->
    skip;
done_at(Time, Now) ->
    try calendar:rfc3339_to_system_time(binary_to_list(Time), [{unit, second}]) of
        At ->
            {_, {H, M, _}} = calendar:system_time_to_local_time(At, second),
            io_lib:format("done about ~2..0B:~2..0B (~s left)",
                          [H, M, inky_fmt:duration(max(0, At - Now))])
    catch _:_ ->
            skip
    end.

remote(<<"true">>) -> "remote control on";
remote(<<"false">>) -> "remote control off";
remote(_) -> skip.

reason(token_rejected) -> "SmartThings token rejected, it may have expired";
reason({http, Status, Msg}) -> io_lib:format("HTTP ~p: ~ts", [Status, Msg]);
reason(Other) -> io_lib:format("~0p", [Other]).
