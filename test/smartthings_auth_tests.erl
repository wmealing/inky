-module(smartthings_auth_tests).

%% The pure pieces of the token owner: reading SmartThings' refresh response
%% (it rotates the refresh token every time) and the Basic auth header.

-include_lib("eunit/include/eunit.hrl").

parse_token_response_test() ->
    Resp = iolist_to_binary(json:encode(#{<<"access_token">> => <<"new-access">>,
                         <<"refresh_token">> => <<"rotated-refresh">>,
                         <<"token_type">> => <<"bearer">>,
                         <<"expires_in">> => 86400,
                         <<"scope">> => <<"r:devices:* x:devices:*">>})),
    ?assertEqual({ok, #{access_token => <<"new-access">>,
                        refresh_token => <<"rotated-refresh">>,
                        expires_in => 86400}},
                 smartthings_auth:parse_token_response(Resp)).

%% expires_in sometimes arrives as a string; it must still come back an int.
parse_token_response_string_expiry_test() ->
    Resp = iolist_to_binary(json:encode(#{<<"access_token">> => <<"a">>,
                         <<"refresh_token">> => <<"r">>,
                         <<"expires_in">> => <<"86400">>})),
    {ok, #{expires_in := In}} = smartthings_auth:parse_token_response(Resp),
    ?assertEqual(86400, In).

%% A response missing the refresh token is rejected rather than silently
%% leaving us with no way to refresh next time.
parse_token_response_missing_test() ->
    Resp = iolist_to_binary(json:encode(#{<<"access_token">> => <<"a">>, <<"expires_in">> => 86400})),
    ?assertMatch({error, {bad_token_response, _}},
                 smartthings_auth:parse_token_response(Resp)).

parse_token_response_garbage_test() ->
    ?assertMatch({error, {bad_token_response, _}},
                 smartthings_auth:parse_token_response(<<"not json">>)).

basic_auth_test() ->
    %% "id:secret" base64 -> aWQ6c2VjcmV0
    ?assertEqual(<<"Basic aWQ6c2VjcmV0">>,
                 smartthings_auth:basic_auth(<<"id">>, <<"secret">>)).
