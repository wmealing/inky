-module(samsung_controller).

%% Starts, pauses and stops a Samsung washer or dryer through SmartThings
%% (appliance_start / appliance_pause / appliance_stop). Starting or
%% stopping a machine from afar waits for the user's yes; pausing doesn't,
%% since it can be undone.
%%
%% Samsung only accepts a remote start while the machine's remote control
%% is enabled, which someone has to switch on at the machine (the "Smart
%% Control" button) with the door shut and a cycle chosen. When it's off
%% the start is refused here, saying so, rather than sent and rejected.

-behaviour(inky_controller).

-export([name/0, description/0, actions/0, matches/1, needs_confirm/2, act/2,
         describe/2]).
-ifdef(TEST).
-export([pick/2, machine_arg/1]).
-endif.

name() -> <<"appliance">>.

description() -> <<"Controls the Samsung washer or dryer.">>.

actions() ->
    Params = #{<<"type">> => <<"object">>,
               <<"properties">> =>
                   #{<<"device">> => #{<<"type">> => <<"string">>,
                                       <<"description">> =>
                                           <<"Which machine: \"dryer\", \"washer\" or its name. "
                                             "May be left out when there is only one.">>}},
               <<"required">> => []},
    [#{name => <<"start">>, description => <<"Start (or resume) its cycle.">>, parameters => Params},
     #{name => <<"pause">>, description => <<"Pause its cycle.">>, parameters => Params},
     #{name => <<"stop">>, description => <<"Stop its cycle.">>, parameters => Params}].

%% A laundry word plus something to do to it, so "is the dryer done?"
%% gets the sensor, not the controls.
matches(Content) ->
    Things = [<<"dryer">>, <<"washer">>, <<"washing machine">>, <<"laundry">>, <<"appliance">>],
    Verbs = [<<"start">>, <<"stop">>, <<"pause">>, <<"resume">>, <<"turn on">>,
             <<"turn off">>, <<"cancel">>, <<"run">>],
    has_any(Content, Things) andalso has_any(Content, Verbs).

has_any(Content, Words) ->
    lists:any(fun(W) -> binary:match(Content, W) =/= nomatch end, Words).

needs_confirm(<<"pause">>, _Args) -> false;
needs_confirm(_Action, _Args) -> true.

describe(Action, Args) ->
    Which = case maps:get(<<"device">>, Args, <<>>) of
                D when is_binary(D), D =/= <<>> -> D;
                _ -> <<"the machine">>
            end,
    <<Action/binary, " ", Which/binary>>.

act(Action, Args) ->
    case smartthings:devices() of
        {ok, All} ->
            case pick([D || #{kind := K} = D <- All, K =/= other],
                      maps:get(<<"device">>, Args, <<>>)) of
                {ok, Device} -> send(Action, Device);
                {error, Why} -> Why
            end;
        {error, not_configured} ->
            <<"SmartThings isn't set up, so I can't reach the machines.">>;
        {error, token_rejected} ->
            <<"SmartThings rejected the token (it may have expired).">>;
        {error, Reason} ->
            iolist_to_binary(io_lib:format("Couldn't reach SmartThings: ~0p", [Reason]))
    end.

%% By kind ("dryer"), then by name, ignoring case. With nothing named,
%% the only machine there is.
pick([], _) ->
    {error, <<"No Samsung washer or dryer found on the SmartThings account.">>};
pick([Only], Name) when Name =:= <<>>; not is_binary(Name) ->
    {ok, Only};
pick(Devices, Name) when Name =:= <<>>; not is_binary(Name) ->
    {error, iolist_to_binary(["Which one? ", names(Devices)])};
pick(Devices, Name) ->
    Want = string:lowercase(Name),
    ByKind = [D || #{kind := K} = D <- Devices, atom_to_binary(K) =:= Want],
    ByName = [D || #{label := L} = D <- Devices,
                   string:find(string:lowercase(L), Want) =/= nomatch],
    case {ByKind, ByName} of
        {[D], _} -> {ok, D};
        {_, [D]} -> {ok, D};
        _ -> {error, iolist_to_binary(["I don't know which machine \"", Name, "\" is. ",
                                       names(Devices)])}
    end.

names(Devices) ->
    iolist_to_binary(["There is: ",
                      lists:join(", ", [L || #{label := L} <- Devices]), "."]).

send(Action, #{id := Id, label := Label, kind := Kind}) ->
    Status = case smartthings:status(Id) of
                 {ok, S} -> S;
                 _ -> #{}
             end,
    case Action =:= <<"start">> andalso maps:get(remote_control, Status, undefined) of
        <<"false">> ->
            iolist_to_binary([Label, " has remote control switched off, so Samsung won't "
                              "let it start remotely. Press Smart Control on the machine "
                              "first."]);
        _ ->
            %% dryerOperatingState / washerOperatingState
            Cap = <<(atom_to_binary(Kind))/binary, "OperatingState">>,
            case smartthings:command(Id, Cap, <<"setMachineState">>, [machine_arg(Action)]) of
                ok ->
                    %% Re-read now, so a question straight after sees it.
                    try inky_sensor_server:poll_now(samsung_sensor) catch _:_ -> ok end,
                    iolist_to_binary([Label, ": ", past(Action), "."]);
                {error, token_rejected} ->
                    <<"SmartThings rejected the token (it may have expired).">>;
                {error, {http, Code, Msg}} ->
                    iolist_to_binary(io_lib:format("~ts refused: HTTP ~p, ~ts", [Label, Code, Msg]));
                {error, Reason} ->
                    iolist_to_binary(io_lib:format("~ts: command failed: ~0p", [Label, Reason]))
            end
    end.

machine_arg(<<"start">>) -> <<"run">>;
machine_arg(<<"pause">>) -> <<"pause">>;
machine_arg(<<"stop">>) -> <<"stop">>.

past(<<"start">>) -> <<"started">>;
past(<<"pause">>) -> <<"paused">>;
past(<<"stop">>) -> <<"stopped">>.
