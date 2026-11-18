-module(slash_command_tests).

-include_lib("eunit/include/eunit.hrl").

parse_test_() ->
    P = fun(Text) -> slash_command:parse(Text, [<<"/plug">>, <<"/plugs">>]) end,
    [?_assertEqual({ok, bare}, P(<<"/plug">>)),
     ?_assertEqual({ok, bare}, P(<<"  /Plugs  ">>)),
     ?_assertEqual({ok, bare}, P(<<"/plug@inky_bot">>)),
     ?_assertEqual({ok, {args, <<"heater on">>}}, P(<<"/plug heater on">>)),
     ?_assertEqual({ok, {args, <<"Heater On">>}}, P(<<"/PLUG@inky_bot \t Heater On ">>)),
     ?_assertEqual({ok, {args, <<"say hi\nthere">>}}, P(<<"/plug\nsay hi\nthere">>)),
     ?_assertEqual({ok, {args, <<"x">>}}, P(<<"/plug\r\nx">>)),
     ?_assertEqual({error, nil}, P(<<"/plugx">>)),
     ?_assertEqual({error, nil}, P(<<"/plug@">>)),
     ?_assertEqual({error, nil}, P(<<"/plug@ on">>)),
     ?_assertEqual({error, nil}, P(<<"plug on">>)),
     ?_assertEqual({error, nil}, P(<<"/tv">>)),
     ?_assertEqual({error, nil}, P(<<>>))].

