-module(inky_app).

-behaviour(application).

-export([start/2, prep_stop/1, stop/1]).

%% Loading inky's modules first brings back any that make hot added since
%% the last deploy:
%% they aren't in the boot script (see inky_plugins). crash_log starts
%% recording supervisor crash reports before anything is supervised.
start(_StartType, _StartArgs) ->
    inky_plugins:modules(),
    crash_log:install(),
    case inky_sup:start_link() of
        {ok, Pid} ->
            inky_lifecycle:started(),
            {ok, Pid};
        Other ->
            Other
    end.

%% Runs before the supervision tree stops, while message_user is still up
%% -- the last moment a goodbye can be sent (inets, which sends it, stops
%% after inky).
prep_stop(State) ->
    inky_lifecycle:stopping(),
    State.

stop(_State) ->
    crash_log:uninstall().
