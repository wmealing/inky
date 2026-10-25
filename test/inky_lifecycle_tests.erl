-module(inky_lifecycle_tests).

-include_lib("eunit/include/eunit.hrl").

has(Text, Part) -> binary:match(Text, Part) =/= nomatch.

clean_restart_test() ->
    T = inky_lifecycle:start_text({stopped, 1000}, 1004),
    ?assert(has(T, <<"back up">>)),
    ?assert(has(T, <<"down for 4s">>)).

unexpected_stop_test() ->
    T = inky_lifecycle:start_text({running, 1000}, 1000 + 7200),
    ?assert(has(T, <<"UNEXPECTED">>)),
    ?assert(has(T, <<"2h">>)).

first_start_test() ->
    ?assert(has(inky_lifecycle:start_text(none, 1), <<"started.">>)).

shows_version_test() ->
    ?assert(has(inky_lifecycle:start_text(none, 1), <<"\nVersion: ">>)).
