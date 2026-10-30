-module(ollama_worker_tests).

-include_lib("eunit/include/eunit.hrl").

msgs(N) -> [#{<<"n">> => I} || I <- lists:seq(1, N)].

%% The system prompt stays; the oldest of the rest go.
trim_keeps_system_and_newest_test() ->
    [S | Rest] = [system | msgs(50)],
    ?assertEqual([S | lists:nthtail(10, Rest)], ollama_worker:trim([S | Rest], 40)).

trim_leaves_short_history_alone_test() ->
    H = [system | msgs(3)],
    ?assertEqual(H, ollama_worker:trim(H, 40)).
