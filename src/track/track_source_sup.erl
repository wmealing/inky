-module(track_source_sup).

%% One child per enabled tracking source. Separate from track_sup's own
%% children for the same reason inky_sensor_sup is separate from inky_sup: a
%% source whose broker or hardware is missing crash-loops on this budget, not
%% on the one that keeps track_store and track_engine alive.

-behaviour(supervisor).

-export([start_link/0, sources/0, running/0]).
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
    case application:get_key(inky, modules) of
        {ok, Modules} -> lists:filter(fun is_source/1, Modules);
        undefined -> []
    end.

is_source(Module) ->
    case code:ensure_loaded(Module) of
        {module, Module} ->
            Attrs = Module:module_info(attributes),
            lists:member(track_source, lists:flatten(proplists:get_all_values(behaviour, Attrs)));
        _ ->
            false
    end.

safe_enabled(M) ->
    try M:enabled() =:= true
    catch _:_ -> false
    end.

catch_children() ->
    try supervisor:which_children(?MODULE)
    catch _:_ -> []
    end.
