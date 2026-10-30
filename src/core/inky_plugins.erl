-module(inky_plugins).

%% Plug-in discovery: the modules of the inky application that declare a
%% behaviour. Tools, controllers, sensors and track sources are all found
%% this way, so adding one is just adding a module that says
%% -behaviour(inky_tool) (or inky_controller, inky_sensor, track_source).

-export([implementing/1]).

-spec implementing(atom()) -> [module()].
implementing(Behaviour) ->
    case application:get_key(inky, modules) of
        {ok, Modules} -> [M || M <- Modules, declares(M, Behaviour)];
        undefined -> []
    end.

declares(Module, Behaviour) ->
    case code:ensure_loaded(Module) of
        {module, Module} ->
            Attrs = Module:module_info(attributes),
            lists:member(Behaviour, lists:append(proplists:get_all_values(behaviour, Attrs)));
        _ ->
            false
    end.
