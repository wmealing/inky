-module(track_tool_tests).

-include_lib("eunit/include/eunit.hrl").

%% With no Mnesia running there are no names, so this is the phrase list.
offered(Text) -> track_tool:matches(string:lowercase(Text)).

matches_test_() ->
    [?_assert(offered(T)) || T <- [<<"who is not home, and what is the weather like tommorow ?">>,
                                   <<"Who's home?">>, <<"who's home ?">>, <<"is anyone home">>,
                                   <<"who's out tonight">>, <<"Is everyone home.">>]].

not_offered_test_() ->
    [?_assertNot(offered(T)) || T <- [<<"what's the weather tomorrow">>,
                                      <<"list my home directory">>,
                                      <<"homework help">>]].
