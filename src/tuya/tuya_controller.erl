-module(tuya_controller).

%% Switches the smart plugs (tuya_plug) for the model. None of it waits for
%% a yes. Plain "turn off the <name>" usually never gets here: tuya_command
%% takes it first.

-behaviour(inky_controller).

-export([name/0, description/0, actions/0, matches/1, needs_confirm/2, act/2]).

name() -> <<"plug">>.

description() -> <<"Switches a smart plug, or its USB ports.">>.

actions() ->
    Params = #{<<"type">> => <<"object">>,
               <<"properties">> =>
                   #{<<"device">> => #{<<"type">> => <<"string">>,
                                       <<"description">> => <<"Which plug, by name.">>,
                                       <<"enum">> => [N || #{name := N} <- tuya_plug:all()]},
                     <<"usb">> => #{<<"type">> => <<"boolean">>,
                                    <<"description">> => <<"Switch its USB ports rather than the outlet.">>}},
               <<"required">> => [<<"device">>]},
    [#{name => <<"on">>, description => <<"Turn it on.">>, parameters => Params},
     #{name => <<"off">>, description => <<"Turn it off.">>, parameters => Params}].

%% A plug (by kind or name) and something to do to it, so "is the heater
%% on?" gets the sensor, not the switch.
matches(Content) ->
    Thing = re:run(Content, "\\b(plugs?|sockets?|usb)\\b", [unicode]) =/= nomatch
        orelse lists:any(fun(#{name := N}) -> binary:match(Content, string:lowercase(N)) =/= nomatch end,
                         tuya_plug:all()),
    Verb = re:run(Content, "\\b(turn|switch|power|cut|on|off)\\b", [unicode]) =/= nomatch,
    Thing andalso Verb.

needs_confirm(_Action, _Args) -> false.

act(Action, #{<<"device">> := Name} = Args) when is_binary(Name) ->
    Outlet = case maps:get(<<"usb">>, Args, false) of
                 true -> usb;
                 _ -> main
             end,
    tuya_command:switch(Name, Outlet, Action =:= <<"on">>);
act(_Action, _Args) ->
    <<"Which plug?">>.
