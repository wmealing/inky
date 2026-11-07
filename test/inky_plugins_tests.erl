-module(inky_plugins_tests).

%% Discovery goes by the beams in inky's ebin, so a module make hot added (not in
%% inky.app) is found, and loaded again if it isn't loaded, as after a restart.
%% The hot-added one goes into an ebin of its own here, not inky's, which tests
%% running alongside list.

-include_lib("eunit/include/eunit.hrl").

finds_the_app_modules_test() ->
    Mods = inky_plugins:modules(),
    ?assert(lists:member(inky, Mods)),
    ?assert(lists:member(weather_tool, inky_plugins:implementing(inky_tool))).

hot_added_module_is_found_and_reloaded_test_() ->
    {setup,
     fun() ->
         Dir = filename:join(filename:basedir(user_cache, "inky"),
                             "plugins_" ++ integer_to_list(erlang:unique_integer([positive]))),
         ok = filelib:ensure_path(Dir),
         Src = filename:join(Dir, "plugins_probe.erl"),
         ok = file:write_file(Src, "-module(plugins_probe).\n-behaviour(plugins_probe_kind).\n"),
         Src
     end,
     fun(Src) ->
         code:purge(plugins_probe), code:delete(plugins_probe), code:purge(plugins_probe),
         file:del_dir_r(filename:dirname(Src))
     end,
     fun(Src) ->
         Ebin = filename:dirname(Src),
         {ok, [{plugins_probe, new, _}]} = reload:compile([Src], #{outdir => Ebin}),
         Found = inky_plugins:implementing(plugins_probe_kind, Ebin),
         %% Unloaded, as after a restart: discovery loads it again.
         code:purge(plugins_probe), code:delete(plugins_probe), code:purge(plugins_probe),
         Unloaded = erlang:module_loaded(plugins_probe),
         Again = inky_plugins:implementing(plugins_probe_kind, Ebin),
         [?_assertEqual([plugins_probe], Found),
          ?_assertNot(Unloaded),
          ?_assertEqual([plugins_probe], Again),
          ?_assert(erlang:module_loaded(plugins_probe))]
     end}.

%% Only sensors and track sources get a process; anything else starts nothing.
start_new_ignores_other_modules_test() ->
    ?assertEqual([], reload:start_new([weather_tool, inky_fmt])).
