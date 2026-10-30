-module(inky_env_tests).

-include_lib("eunit/include/eunit.hrl").

env_test_() ->
    {setup,
     fun() ->
         application:load(inky),
         Old = application:get_all_env(inky),
         application:set_env(inky, track, [{away, [{after_s, 120}]}, {lan, #{interval => 5}}]),
         application:set_env(inky, flat, 7),
         application:set_env(inky, unset, undefined),
         Old
     end,
     fun(Old) ->
         [application:unset_env(inky, K) || {K, _} <- application:get_all_env(inky)],
         [application:set_env(inky, K, V) || {K, V} <- Old]
     end,
     [?_assertEqual(120, inky_env:get([track, away, after_s], 300)),
      ?_assertEqual(5, inky_env:get([track, lan, interval], 60)),           %% maps too
      ?_assertEqual(300, inky_env:get([track, away, probe_s], 300)),        %% missing key
      ?_assertEqual(d, inky_env:get([flat, deeper], d)),                    %% not a container
      ?_assertEqual(d, inky_env:get([nothing_here], d)),
      ?_assertEqual(7, inky_env:get([flat], 0)),
      ?_assertEqual(d, inky_env:get([unset], d)),                           %% declared, no value
      ?_assertEqual([{after_s, 120}], proplists:get_value(away, inky_env:section(track)))]}.
