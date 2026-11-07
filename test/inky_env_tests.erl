-module(inky_env_tests).

-include_lib("eunit/include/eunit.hrl").

%% Keys of its own (inky_env_t_*), set and removed alone, so tests running
%% alongside never see their env change.
env_test_() ->
    {setup,
     fun() ->
         application:load(inky),
         application:set_env(inky, inky_env_t_nest, [{away, [{after_s, 120}]}, {lan, #{interval => 5}}]),
         application:set_env(inky, inky_env_t_flat, 7),
         application:set_env(inky, inky_env_t_unset, undefined)
     end,
     fun(_) ->
         [application:unset_env(inky, K) || K <- [inky_env_t_nest, inky_env_t_flat, inky_env_t_unset]]
     end,
     [?_assertEqual(120, inky_env:get([inky_env_t_nest, away, after_s], 300)),
      ?_assertEqual(5, inky_env:get([inky_env_t_nest, lan, interval], 60)),           %% maps too
      ?_assertEqual(300, inky_env:get([inky_env_t_nest, away, probe_s], 300)),        %% missing key
      ?_assertEqual(d, inky_env:get([inky_env_t_flat, deeper], d)),                   %% not a container
      ?_assertEqual(d, inky_env:get([inky_env_t_nothing_here], d)),
      ?_assertEqual(7, inky_env:get([inky_env_t_flat], 0)),
      ?_assertEqual(d, inky_env:get([inky_env_t_unset], d)),                          %% declared, no value
      ?_assertEqual([{after_s, 120}], proplists:get_value(away, inky_env:section(inky_env_t_nest)))]}.

%% set_local/1: over the app env, for this process only.
local_test_() ->
    {setup, local,
     fun() ->
         application:load(inky),
         application:set_env(inky, inky_env_t_local, [{a, 1}, {b, 2}]),
         inky_env:set_local(#{inky_env_t_local => [{a, 10}]}),
         inky_env:set_local(#{inky_env_t_other => x})                                 %% merged, not replaced
     end,
     fun(_) ->
         inky_env:unset_local(),
         application:unset_env(inky, inky_env_t_local)
     end,
     fun(_) ->
         Self = self(),
         spawn(fun() -> Self ! {elsewhere, inky_env:get([inky_env_t_local, a], none)} end),
         Elsewhere = receive {elsewhere, V} -> V after 1000 -> timeout end,
         [?_assertEqual(10, inky_env:get([inky_env_t_local, a], none)),
          %% The whole top-level value is replaced, not merged key by key.
          ?_assertEqual(none, inky_env:get([inky_env_t_local, b], none)),
          ?_assertEqual(x, inky_env:get([inky_env_t_other], none)),
          ?_assertEqual(1, Elsewhere),
          ?_test(begin
                     inky_env:unset_local(),
                     ?assertEqual(1, inky_env:get([inky_env_t_local, a], none))
                 end)]
     end}.
