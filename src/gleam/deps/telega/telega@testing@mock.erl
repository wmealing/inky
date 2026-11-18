-module(telega@testing@mock).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([ok_response/1, bool_response/0, message_response/0, client/0, message_client/0, client_with/1, route/2, route_with_body/2, route_with_response/2, routed_client/1, stateful_client/1, get_calls/1, assert_call_count/2, assert_no_calls/1, assert_called_with_path/2, assert_called_with_body/3]).
-export_type([api_call/0, mock_route/0]).
-moduledoc(~" Mock client and assertion utilities for testing bot API interactions.

 ```gleam
 import telega/testing/mock

 let #(client, calls) = mock.client()
 // ... use client in your bot setup ...
 mock.assert_call_count(from: calls, expected: 1)
 ```").

-type api_call() :: {api_call, gleam@http@request:request(binary())}.

-type mock_route() :: {mock_route, binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})}.

-spec ok_response(gleam@json:json()) -> binary().
-doc(~" Wraps a `Json` value into `{\"ok\":true,\"result\":...}` Telegram API response format.").
ok_response(Result) ->
    gleam@json:to_string(gleam@json:object([{~"ok", gleam@json:bool(true)}, {~"result", Result}])).

-spec bool_response() -> binary().
-doc(~" Returns a `{\"ok\":true,\"result\":true}` response string.
 Use for endpoints that return a boolean (e.g. `answerCallbackQuery`, `deleteMessage`).").
bool_response() ->
    ok_response(gleam@json:bool(true)).

-spec message_response() -> binary().
-doc(~" Returns a JSON string representing a valid `{\"ok\":true,\"result\":{...message...}}` response.
 Useful for building custom mock clients that need to return valid Message responses.").
message_response() ->
    ok_response(telega@model@encoder:encode_message(telega@testing@factory:message(~""))).

-spec client() -> {telega@client:telegram_client(), gleam@erlang@process:subject(api_call())}.
-doc(~" Creates a mock Telegram client that records all API calls
 and returns 200 OK with an empty successful response.
 Note: This response will NOT decode as a valid Message.
 Use `message_client()` if your handlers call reply functions.").
client() ->
    Calls = gleam@erlang@process:new_subject(),
    Fetch_client = fun(Req) ->
        gleam@erlang@process:send(Calls, {api_call, Req}),
        {ok, begin
            _pipe = gleam@http@response:new(200),
            gleam@http@response:set_body(_pipe, ~"{\"ok\":true,\"result\":{}}")
        end}
    end,
    Telegram_client = telega@client:new(~"test_token", Fetch_client),
    {Telegram_client, Calls}.

-spec message_client() -> {telega@client:telegram_client(), gleam@erlang@process:subject(api_call())}.
-doc(~" Creates a mock Telegram client that records all API calls
 and returns 200 OK with a valid Message response.
 Use this when your handlers call `reply.with_text` or other reply functions.").
message_client() ->
    Response_body = message_response(),
    Calls = gleam@erlang@process:new_subject(),
    Fetch_client = fun(Req) ->
        gleam@erlang@process:send(Calls, {api_call, Req}),
        {ok, begin
            _pipe = gleam@http@response:new(200),
            gleam@http@response:set_body(_pipe, Response_body)
        end}
    end,
    Telegram_client = telega@client:new(~"test_token", Fetch_client),
    {Telegram_client, Calls}.

-spec client_with(fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {telega@client:telegram_client(), gleam@erlang@process:subject(api_call())}.
-doc(~" Creates a mock client with a custom response handler.").
client_with(Handler) ->
    Calls = gleam@erlang@process:new_subject(),
    Fetch_client = fun(Req) ->
        gleam@erlang@process:send(Calls, {api_call, Req}),
        Handler(Req)
    end,
    Telegram_client = telega@client:new(~"test_token", Fetch_client),
    {Telegram_client, Calls}.

-spec route(binary(), fun((gleam@http@request:request(binary())) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> mock_route().
-doc(~" Creates a route that matches requests whose path contains `path_contains`
 and delegates to the given handler function.").
route(Path_contains, Handler) ->
    {mock_route, Path_contains, Handler}.

-spec route_with_body(binary(), binary()) -> mock_route().
-doc(~" Creates a route that matches requests whose path contains `path_contains`
 and returns a 200 OK with the given body string.").
route_with_body(Path_contains, Body) ->
    {mock_route, Path_contains, fun(_) ->
        {ok, begin
            _pipe = gleam@http@response:new(200),
            gleam@http@response:set_body(_pipe, Body)
        end}
    end}.

-spec route_with_response(binary(), binary()) -> mock_route().
-doc(~" Creates a route that matches requests whose path contains `path_contains`
 and returns a 200 OK with the given response string (from `ok_response`, `bool_response`, etc.).
 Prefer this over `route_with_body` for type-safe response building.").
route_with_response(Path_contains, Response_body) ->
    {mock_route, Path_contains, fun(_) ->
        {ok, begin
            _pipe = gleam@http@response:new(200),
            gleam@http@response:set_body(_pipe, Response_body)
        end}
    end}.

-spec find_matching_route(list(mock_route()), gleam@http@request:request(binary())) -> {ok, mock_route()} | {error, nil}.
find_matching_route(Routes, Req) ->
    gleam@list:find(Routes, fun(R) ->
        gleam_stdlib:contains_string(erlang:element(8, Req), erlang:element(2, R))
    end).

-spec routed_client(list(mock_route())) -> {telega@client:telegram_client(), gleam@erlang@process:subject(api_call())}.
-doc(~" Creates a mock client that routes requests through a list of `MockRoute`s.
 Routes are checked in order; first match wins. Unmatched requests fall back
 to a default `message_response()`.").
routed_client(Routes) ->
    Default_body = message_response(),
    Calls = gleam@erlang@process:new_subject(),
    Fetch_client = fun(Req) ->
        gleam@erlang@process:send(Calls, {api_call, Req}),
        case find_matching_route(Routes, Req) of
            {ok, Matched_route} ->
                (erlang:element(3, Matched_route))(Req);

            {error, _} ->
                {ok, begin
                    _pipe = gleam@http@response:new(200),
                    gleam@http@response:set_body(_pipe, Default_body)
                end}
        end
    end,
    Telegram_client = telega@client:new(~"test_token", Fetch_client),
    {Telegram_client, Calls}.

-spec stateful_client(fun((gleam@http@request:request(binary()), integer()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()})) -> {telega@client:telegram_client(), gleam@erlang@process:subject(api_call())}.
-doc(~" Creates a mock client that passes a 0-based call counter to the handler.
 Useful for returning different responses based on call order.").
stateful_client(Handler) ->
    Calls = gleam@erlang@process:new_subject(),
    Counter = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(Counter, 0),
    Fetch_client = fun(Req) ->
        case gleam@erlang@process:'receive'(Counter, 1000) of
            {ok, N} ->
                gleam@erlang@process:send(Counter, N + 1),
                gleam@erlang@process:send(Calls, {api_call, Req}),
                Handler(Req, N);

            _value ->
                erlang:error(#{
                    gleam_error => let_assert,
                    message => ~"Pattern match failed, no pattern matched the value.",
                    file => ~"src/telega/testing/mock.gleam",
                    module => ~"telega/testing/mock",
                    function => ~"stateful_client",
                    line => 175,
                    value => _value,
                    start => 6324,
                    'end' => 6373,
                    pattern_start => 6335,
                    pattern_end => 6340
                })
        end
    end,
    Telegram_client = telega@client:new(~"test_token", Fetch_client),
    {Telegram_client, Calls}.

-spec drain_calls(gleam@erlang@process:subject(api_call()), list(api_call())) -> list(api_call()).
drain_calls(Subject, Acc) ->
    case gleam@erlang@process:'receive'(Subject, 0) of
        {ok, Call} ->
            drain_calls(Subject, [Call | Acc]);

        {error, _} ->
            lists:reverse(Acc)
    end.

-spec get_calls(gleam@erlang@process:subject(api_call())) -> list(api_call()).
-doc(~" Drains all recorded API calls from the subject.").
get_calls(Subject) ->
    drain_calls(Subject, []).

-spec assert_call_count(gleam@erlang@process:subject(api_call()), integer()) -> list(api_call()).
-doc(~" Asserts the number of recorded API calls equals the expected count.").
assert_call_count(Subject, Expected) ->
    Calls = get_calls(Subject),
    Count = erlang:length(Calls),
    case Count =:= Expected of
        true ->
            Calls;

        false ->
            erlang:error(#{
                gleam_error => panic,
                message => <<<<<<"Expected "/utf8, (gleam@string:inspect(Expected))/binary>>/binary, " API calls, got "/utf8>>/binary, (gleam@string:inspect(Count))/binary>>,
                file => ~"src/telega/testing/mock.gleam",
                module => ~"telega/testing/mock",
                function => ~"assert_call_count",
                line => 206
            })
    end.

-spec assert_no_calls(gleam@erlang@process:subject(api_call())) -> nil.
-doc(~" Asserts no API calls were recorded.").
assert_no_calls(Subject) ->
    Calls = get_calls(Subject),
    case gleam@list:is_empty(Calls) of
        true ->
            nil;

        false ->
            erlang:error(#{
                gleam_error => panic,
                message => <<"Expected no API calls, got "/utf8, (gleam@string:inspect(erlang:length(Calls)))/binary>>,
                file => ~"src/telega/testing/mock.gleam",
                module => ~"telega/testing/mock",
                function => ~"assert_no_calls",
                line => 221
            })
    end.

-spec assert_called_with_path(gleam@erlang@process:subject(api_call()), binary()) -> api_call().
-doc(~" Asserts at least one API call was made to a path containing the given string.").
assert_called_with_path(Subject, Path_contains) ->
    Calls = get_calls(Subject),
    case gleam@list:find(Calls, fun(Call) ->
        gleam_stdlib:contains_string(erlang:element(8, erlang:element(2, Call)), Path_contains)
    end) of
        {ok, Call} ->
            Call;

        {error, _} ->
            erlang:error(#{
                gleam_error => panic,
                message => <<<<<<"No API call found with path containing '"/utf8, Path_contains/binary>>/binary, "'. Calls: "/utf8>>/binary, (gleam@string:inspect(Calls))/binary>>,
                file => ~"src/telega/testing/mock.gleam",
                module => ~"telega/testing/mock",
                function => ~"assert_called_with_path",
                line => 240
            })
    end.

-spec assert_called_with_body(gleam@erlang@process:subject(api_call()), binary(), binary()) -> api_call().
-doc(~" Asserts at least one API call was made to a path containing `path_contains`
 and whose request body contains `body_contains`.").
assert_called_with_body(Subject, Path_contains, Body_contains) ->
    Calls = get_calls(Subject),
    case gleam@list:find(Calls, fun(Call) ->
        gleam_stdlib:contains_string(erlang:element(8, erlang:element(2, Call)), Path_contains) andalso gleam_stdlib:contains_string(erlang:element(4, erlang:element(2, Call)), Body_contains)
    end) of
        {ok, Call} ->
            Call;

        {error, _} ->
            erlang:error(#{
                gleam_error => panic,
                message => <<<<<<<<<<"No API call found with path containing '"/utf8, Path_contains/binary>>/binary, "' and body containing '"/utf8>>/binary, Body_contains/binary>>/binary, "'. Calls: "/utf8>>/binary, (gleam@string:inspect(Calls))/binary>>,
                file => ~"src/telega/testing/mock.gleam",
                module => ~"telega/testing/mock",
                function => ~"assert_called_with_body",
                line => 265
            })
    end.

