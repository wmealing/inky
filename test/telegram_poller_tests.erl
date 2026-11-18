-module(telegram_poller_tests).

-include_lib("eunit/include/eunit.hrl").

backoff_test() ->
    ?assertEqual([1000, 2000, 4000, 8000, 16000, 32000, 60000, 60000],
                 [telegram_poller:backoff(N) || N <- lists:seq(1, 8)]),
    ?assertEqual(60000, telegram_poller:backoff(1000)).
