-module(inky_plugins).

%% Plug-in discovery: the modules of the inky application that declare a
%% behaviour. Tools, controllers, sensors and track sources are all found
%% this way, so adding one is just adding a module that says
%% -behaviour(inky_tool) (or inky_controller, inky_sensor, track_source).
%%
%% The modules are the beams in inky's ebin, not inky.app's list: a module
%% hot-loaded by reload:compile/2 (make hot) is written there but isn't in the
%% .app read at boot. The release runs in embedded mode, which loads only the
%% boot script's modules and nothing on demand, so modules/0 loads any that
%% aren't loaded yet; inky_app:start/2 calls it first, so a hot-added module is
%% back after a restart too.

-export([implementing/1, modules/0]).

-spec implementing(atom()) -> [module()].
implementing(Behaviour) ->
    [M || M <- modules(), declares(M, Behaviour)].

-spec modules() -> [module()].
modules() ->
    case code:lib_dir(inky) of
        {error, _} ->
            case application:get_key(inky, modules) of
                {ok, Modules} -> Modules;
                undefined -> []
            end;
        Dir ->
            Ebin = filename:join(Dir, "ebin"),
            [M || F <- lists:sort(filelib:wildcard("*.beam", Ebin)),
                  M <- [list_to_atom(filename:rootname(F))],
                  ensure_loaded(M, filename:join(Ebin, filename:rootname(F)))]
    end.

ensure_loaded(Module, Path) ->
    erlang:module_loaded(Module) orelse
        case code:load_abs(Path) of
            {module, Module} -> true;
            _ -> false
        end.

declares(Module, Behaviour) ->
    Attrs = Module:module_info(attributes),
    lists:member(Behaviour, lists:append(proplists:get_all_values(behaviour, Attrs))).
