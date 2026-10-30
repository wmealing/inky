-module(inky_tool_tests).

-include_lib("eunit/include/eunit.hrl").

mentions_test() ->
    ?assert(inky_tool:mentions(<<"is it raining">>, [<<"weather">>, <<"rain">>])),
    ?assertNot(inky_tool:mentions(<<"hello">>, [<<"weather">>])).

function_schema_test() ->
    ?assertEqual(
       #{<<"type">> => <<"function">>,
         <<"function">> =>
             #{<<"name">> => <<"get_weather">>,
               <<"description">> => <<"Weather.">>,
               <<"parameters">> =>
                   #{<<"type">> => <<"object">>,
                     <<"required">> => [<<"location">>],
                     <<"properties">> =>
                         #{<<"location">> => #{<<"type">> => <<"string">>, <<"description">> => <<"Where.">>},
                           <<"day">> => #{<<"type">> => <<"string">>, <<"enum">> => [<<"today">>]}}}}},
       inky_tool:function(<<"get_weather">>, <<"Weather.">>,
                          #{location => {string, <<"Where.">>},
                            day => #{<<"type">> => <<"string">>, <<"enum">> => [<<"today">>]}},
                          [location])).

%% No required list at all when nothing is required.
no_required_test() ->
    #{<<"function">> := #{<<"parameters">> := P}} = inky_tool:function(<<"x">>, <<"X.">>, #{}),
    ?assertNot(maps:is_key(<<"required">>, P)).
