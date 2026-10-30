-module(validate_tests).

-include_lib("eunit/include/eunit.hrl").

allowed_users_test_() ->
    {setup,
     fun() -> application:load(inky), application:set_env(inky, allowed_users, ["wmealing", <<"Athene">>]) end,
     fun(_) -> application:unset_env(inky, allowed_users) end,
     [?_assert(validate:for(<<"wmealing">>)),
      ?_assert(validate:for(<<"athene">>)),          %% case doesn't matter
      ?_assertNot(validate:for(<<"natv631">>)),
      ?_assertNot(validate:for(<<>>))]}.             %% no username: never

default_is_the_owner_test() ->
    application:load(inky),
    application:unset_env(inky, allowed_users),
    ?assert(validate:for(<<"wmealing">>)),
    ?assertNot(validate:for(<<"someone">>)).
