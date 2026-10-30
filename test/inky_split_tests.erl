-module(inky_split_tests).

-include_lib("eunit/include/eunit.hrl").

compound_test_() ->
    [?_assert(inky_split:looks_compound(T))
     || T <- [<<"who is not home, and what is the weather like tommorow ?">>,
              <<"who's home? what's the weather?">>,
              <<"check the dryer, how long has it got">>,
              <<"start the washer; then the dryer">>]].

single_test_() ->
    [?_assertNot(inky_split:looks_compound(T))
     || T <- [<<"who's home?">>, <<"what's the weather tomorrow">>,
              <<"where is Andrew's phone">>,     %% "and" only inside a word
              <<"how much disk space is free">>]].

parse_test_() ->
    Q = <<"who is not home, and what is the weather like tommorow ?">>,
    [?_assertEqual([<<"who is not home?">>, <<"what is the weather like tomorrow?">>],
                   inky_split:parse(<<"{\"questions\":[\"who is not home?\",\" what is the weather like tomorrow? \"]}">>, Q)),
     %% One part, nothing usable, or garbage: keep the message whole.
     ?_assertEqual([Q], inky_split:parse(<<"{\"questions\":[\"who is not home?\"]}">>, Q)),
     ?_assertEqual([Q], inky_split:parse(<<"{\"questions\":[\"\", 3]}">>, Q)),
     ?_assertEqual([Q], inky_split:parse(<<"not json">>, Q)),
     ?_assertEqual([Q], inky_split:parse(<<"{\"answer\":\"42\"}">>, Q)),
     %% Far longer than the message: it answered rather than split.
     ?_assertEqual([Q], inky_split:parse(iolist_to_binary(
                                           [<<"{\"questions\":[\"">>, binary:copy(<<"x">>, 200),
                                            <<"\",\"">>, binary:copy(<<"y">>, 200), <<"\"]}">>]), Q)),
     ?_assertEqual([Q], inky_split:parse(<<"{\"questions\":[\"a\",\"b\",\"c\",\"d\",\"e\",\"f\"]}">>, Q))].
