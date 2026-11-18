-module(inky_tests).

-include_lib("eunit/include/eunit.hrl").

clear_command_test_() ->
    Yes = [<<"/clear">>, <<"/new">>, <<"/reset">>, <<"/clear@inkybot">>, <<"/NEW">>,
           <<"clear the context">>, <<"clear context">>, <<"reset our conversation">>,
           <<"new conversation">>, <<"start over">>, <<"start fresh!">>],
    No = [<<"/clearly">>, <<"clear the dryer">>, <<"start the dryer">>,
          <<"what's new?">>, <<"/newsfeed">>, <<"clear">>],
    [?_assert(inky:is_clear_command(T)) || T <- Yes] ++
        [?_assertNot(inky:is_clear_command(T)) || T <- No].
