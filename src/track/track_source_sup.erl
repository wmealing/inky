-module(track_source_sup).

%% One child per enabled tracking source. Separate from track_sup's own
%% children for the same reason inky_sensor_sup is separate from inky_sup: a
%% source whose broker or hardware is missing crash-loops on this budget, not
%% on the one that keeps track_store and track_engine alive.

-behaviour(supervisor).

-export([start_link/0, sources/0, running/0, add/1]).
-export([init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

%% Every module carrying -behaviour(track_source) whose enabled/0 says yes.
sources() ->
    [M || M <- discover(), safe_enabled(M)].

running() ->
    [M || {M, Pid, _, _} <- catch_children(), is_pid(Pid)].

init([]) ->
    Sources = sources(),
    io:format("TRACK SOURCES: starting ~p~n", [Sources]),
    {ok, {{one_for_one, 10, 60}, [child_spec(M) || M <- Sources]}}.

child_spec(Mod) ->
    #{id => Mod,
      start => {Mod, start_link, []},
      restart => transient,
      shutdown => 5000,
      type => worker,
      modules => [Mod]}.

discover() ->
    inky_plugins:implementing(track_source).

%% Start a source that appeared after this supervisor did (hot-loaded by make
%% hot), if its enabled/0 says yes.
add(Mod) ->
    case safe_enabled(Mod) of
        true -> supervisor:start_child(?MODULE, child_spec(Mod));
        false -> {skipped, disabled}
    end.

safe_enabled(M) ->
    try M:enabled() =:= true
    catch _:_ -> false
    end.

catch_children() ->
    try supervisor:which_children(?MODULE)
    catch _:_ -> []
    end.
