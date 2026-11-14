-module(tuya_sensor).

%% The smart plugs (tuya_plug): each one on or off, its USB ports, and what
%% it's drawing. A plug that doesn't answer is reported as such; only when
%% none answers is the read a failure, and the server keeps the last one.

-behaviour(inky_sensor).

-export([name/0, description/0, interval/0, init/0, read/1, format/1,
         read_timeout/0, keywords/0]).

name() -> <<"plugs">>.

description() ->
    <<"The smart plugs, by name: each on or off, USB ports, and power draw in watts.">>.

interval() -> inky_env:get([tuya, interval], 60000).

%% Plugs are read at once, each within its own 8s.
read_timeout() -> 10000.

%% The plugs' names too, so "is the heater on?" offers this.
keywords() ->
    Names = [string:lowercase(N) || #{name := N} <- tuya_plug:all()],
    [<<"plug">>, <<"socket">>, <<"switch">>, <<"watts">>, <<"power">> | Names].

init() ->
    {ok, #{}}.

read(State) ->
    case tuya_plug:statuses() of
        [] ->
            {ok, [], State};
        Reading ->
            case [ok || {_, {ok, _}} <- Reading] of
                [] -> {error, none_answered};
                _ -> {ok, Reading, State}
            end
    end.

format([]) ->
    tuya_command:overview();
format(Reading) ->
    tuya_command:lines(Reading).
