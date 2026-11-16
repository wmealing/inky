-module(crash_command).

%% /crashes: how often inky's processes have gone down, as a picture
%% (crash_chart) with the totals and the newest crash under it. Answered
%% in inky:routes/0 before the model.
%%
%%   /crashes      the last 2 days
%%   /crashes 7    the last week (365 days at most)

-export([handle/2, status/0]).
%% Pure, for tests.
-export([days/1]).

-define(INFO_MS, 1000).
%% Never shown, in the picture or its caption: crash_sensor is the watcher,
%% not something being watched.
-define(HIDDEN, [<<"crash_sensor">>]).

handle(Text, _Ctx) ->
    case re:run(string:trim(Text), "^/crash(?:es)?(?:@\\S+)?(?:\\s+(.*))?$",
                [caseless, unicode, dotall, {capture, all_but_first, binary}]) of
        {match, []} -> reply(2);
        {match, [Args]} ->
            case days(string:lowercase(string:trim(Args))) of
                {ok, Days} -> reply(Days);
                error -> {reply, <<"Try /crashes, or /crashes 7 for a week.">>}
            end;
        nomatch -> pass
    end.

-spec days(binary()) -> {ok, pos_integer()} | error.
days(<<>>) -> {ok, 2};
days(W) ->
    case re:run(W, "^(\\d{1,3})\\s*(?:d|days?)?$", [{capture, all_but_first, binary}]) of
        {match, [N]} -> {ok, min(365, max(1, binary_to_integer(N)))};
        nomatch -> error
    end.

%% A picture that couldn't be drawn still gets its numbers.
reply(Days) ->
    To = erlang:system_time(second),
    From = To - Days * 86400,
    Entries = [E || #{child := C} = E <- crash_log:read(), not lists:member(C, ?HIDDEN)],
    Caption = crash_chart:caption(Entries, From, To),
    try crash_chart:render(Entries, From, To, status()) of
        Png -> {reply_photo, Png, Caption}
    catch Class:Reason:Stack ->
            io:format("CRASHES: chart failed: ~p:~p ~p~n", [Class, Reason, Stack]),
            {reply, Caption}
    end.

%% Every process under inky_sup, depth first, as crash_chart:status() rows.
%% Sensors also say whether their reads are failing, asked all at once, so
%% a sensor in the middle of a slow read costs ?INFO_MS, not that per sensor.
-spec status() -> [crash_chart:status()].
status() ->
    Rows = walk(inky_sup),
    Sensors = [Pid || {_, Pid, sensor} <- Rows],
    Infos = maps:from_list(parallel_info(Sensors)),
    [row(Name, Pid, Kind, Infos) || {Name, Pid, Kind} <- Rows, not lists:member(Name, ?HIDDEN)].

walk(Sup) ->
    Children = try supervisor:which_children(Sup)
               catch exit:_ -> []
               end,
    lists:append(
      [case {Type, Pid} of
           {supervisor, P} when is_pid(P) -> walk(P);
           _ -> [{id_text(Id), Pid, kind(Sup, Pid)}]
       end || {Id, Pid, Type, _} <- lists:reverse(Children)]).

kind(inky_sensor_sup, Pid) when is_pid(Pid) -> sensor;
kind(Sup, Pid) when is_pid(Sup), is_pid(Pid) ->
    case process_info(Sup, registered_name) of
        {registered_name, inky_sensor_sup} -> sensor;
        _ -> worker
    end;
kind(_, _) -> worker.

id_text(Id) when is_atom(Id) -> atom_to_binary(Id);
id_text(Id) -> unicode:characters_to_binary(io_lib:format("~0tp", [Id])).

row(Name, Pid, _Kind, _Infos) when not is_pid(Pid) ->
    {Name, down, case Pid of restarting -> <<"restart">>; _ -> <<"down">> end};
row(Name, Pid, sensor, Infos) ->
    case maps:get(Pid, Infos, busy) of
        #{failures := 0} -> {Name, up, <<>>};
        #{failures := N} -> {Name, failing, iolist_to_binary(["fail ", integer_to_list(N)])};
        busy -> {Name, busy, <<"busy">>}
    end;
row(Name, _Pid, worker, _Infos) ->
    {Name, up, <<>>}.

parallel_info(Pids) ->
    Tasks = [{Pid, spawn_monitor(fun() -> exit({info, gen_server:call(Pid, info, ?INFO_MS)}) end)}
             || Pid <- Pids],
    [{Pid, receive
               {'DOWN', Ref, process, P, {info, Info}} when P =:= TaskPid -> Info;
               {'DOWN', Ref, process, _, _} -> busy
           end} || {Pid, {TaskPid, Ref}} <- Tasks].
