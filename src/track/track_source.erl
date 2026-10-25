-module(track_source).

%% Behaviour for a tracking source: a process that turns some external signal
%% (a ping sweep, an Erlang message, an MQTT topic) into observations and
%% hands them to track_engine:observe/3. Implement it in its own module and
%% track_source_sup picks it up -- the same auto-discovery as inky_sensor and
%% inky_tool.
%%
%% Sources normalise and validate before calling the engine (track:validate_*
%% help), and must never block on it: observe/3 is a cast.

%% Short name for logs and the tracking sensor, e.g. <<"lan">>.
-callback name() -> binary().

%% Whether to start at all on this host -- normally "is it configured".
-callback enabled() -> boolean().

-callback start_link() -> {ok, pid()} | ignore | {error, term()}.

%% For track_sensor. Optional; anything useful about the source's health.
-callback stats() -> map().

-optional_callbacks([stats/0]).
