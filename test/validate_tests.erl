-module(validate_tests).

-include_lib("eunit/include/eunit.hrl").

%% Settings through inky_env:set_local/1, seen by this process only:
%% track_tool reads allowed_users too, in tests running alongside.
allowed_users_test_() ->
    {setup, local,
     fun() -> inky_env:set_local(#{allowed_users => ["wmealing", <<"Athene">>]}) end,
     fun(_) -> inky_env:unset_local() end,
     [?_assert(validate:for(<<"wmealing">>)),
      ?_assert(validate:for(<<"athene">>)),          %% case doesn't matter
      ?_assertNot(validate:for(<<"natv631">>)),
      ?_assertNot(validate:for(<<>>))]}.             %% no username: never

%% Unset (undefined counts as unset) is just the owner.
default_is_the_owner_test_() ->
    {setup, local,
     fun() -> inky_env:set_local(#{allowed_users => undefined}) end,
     fun(_) -> inky_env:unset_local() end,
     [?_assert(validate:for(<<"wmealing">>)),
      ?_assertNot(validate:for(<<"someone">>))]}.
