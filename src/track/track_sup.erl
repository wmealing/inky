-module(track_sup).

%% Supervisor for device tracking. See tracking-plan.md.
%%
%% Separate from inky_sup for the same reason as fact_sup and inky_sensor_sup:
%% a tracking failure (unwritable Mnesia dir, a source crash-looping) burns
%% this supervisor's restart budget, never inky_sup's {one_for_one, 3, 5}.
%%
%% rest_for_one, in dependency order:
%%   pg scope `track'  -- event and input groups live here
%%   track_store       -- Mnesia must be up and seeded before anything reads it
%%   track_engine      -- needs the store; its ETS evidence dies with it
%%   track_source_sup  -- sources cast into the engine
%% so restarting any child restarts everything that depends on it.
%%
%% Own pg scope rather than the default one: the default scope only exists if
%% kernel's start_pg is set, and nothing else in inky needs it. A remote node
%% joins with pg:start(track).

-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    Children =
        [#{id => track_pg,
           start => {pg, start_link, [track]},
           restart => permanent, shutdown => 5000, type => worker, modules => [pg]},
         #{id => track_store,
           start => {track_store, start_link, []},
           restart => permanent, shutdown => 10000, type => worker,
           modules => [track_store]},
         #{id => track_engine,
           start => {track_engine, start_link, []},
           restart => permanent, shutdown => 10000,   %% let the raw log close
           type => worker, modules => [track_engine]},
         #{id => track_away,
           start => {track_away, start_link, []},
           restart => permanent, shutdown => 5000, type => worker,
           modules => [track_away]},
         #{id => track_new,
           start => {track_new, start_link, []},
           restart => permanent, shutdown => 5000, type => worker,
           modules => [track_new]},
         #{id => track_source_sup,
           start => {track_source_sup, start_link, []},
           restart => permanent, shutdown => infinity, type => supervisor,
           modules => [track_source_sup]}],
    {ok, {{rest_for_one, 10, 60}, Children}}.
