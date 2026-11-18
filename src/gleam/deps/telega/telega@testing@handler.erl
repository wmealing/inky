-module(telega@testing@handler).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([test_handler/3, with_test_bot_advanced_with_dependencies/4, with_test_bot_advanced/3, with_test_bot/3, with_test_bot_with_dependencies/4]).
-moduledoc(~" Utilities for testing individual handlers in isolation and
 setting up full bot instances with minimal boilerplate.

 ```gleam
 import telega/testing/handler
 import telega/testing/factory
 import telega/testing/mock

 // Test a single handler without a router
 pub fn my_handler_test() {
   let #(ctx, calls) = handler.test_handler(
     session: MySession(count: 0),
     update: factory.text_update(text: \"hello\"),
     handler: fn(ctx, _update) { reply.with_text(ctx, \"hi\") |> result.map(fn(_) { ctx }) },
   )
   mock.assert_call_count(from: calls, expected: 1)
 }

 // Test with a full bot (router + actors)
 pub fn my_bot_test() {
   handler.with_test_bot(
     router: build_router(),
     session: fn() { MySession(count: 0) },
     handler: fn(bot_subject, calls) {
       let update = factory.command_update(\"start\")
       bot.handle_update(bot_subject:, update:)
       mock.assert_call_count(from: calls, expected: 1)
     },
   )
 }
 ```").

-spec test_handler(CAGO, telega@update:update(), fun((telega@context:context(CAGO, CAGP, nil), telega@update:update()) -> {ok, telega@context:context(CAGO, CAGP, nil)} | {error, CAGP})) -> {{ok, telega@context:context(CAGO, CAGP, nil)} | {error, CAGP}, gleam@erlang@process:subject(telega@testing@mock:api_call())}.
-doc(~" Runs a handler function in isolation with a mock client.
 Returns the resulting context and the recorded API calls subject.

 Use this to test a single handler without involving the router or actor system.").
test_handler(Session, Update, Handler) ->
    {Client, Calls} = telega@testing@mock:message_client(),
    Config = telega@testing@context:config_with_client(Client),
    Ctx = telega@context:new(~"test_chat:123", Update, Config, Session, nil, telega@testing@factory:bot_user()),
    Result = Handler(Ctx, Update),
    {Result, Calls}.

-spec with_test_bot_advanced_with_dependencies(fun((telega@context:context(CAIE, CAIF, CAIG), telega@update:update()) -> {ok, telega@context:context(CAIE, CAIF, CAIG)} | {error, CAIF}), telega@bot:session_settings(CAIE, CAIF), CAIG, fun((gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil)) -> nil.
-doc(~" Lowest-level dependencies-aware bot harness: custom router handler, session settings,
 and injected `dependencies`. `with_test_bot` / `with_test_bot_with_dependencies` /
 `with_test_bot_advanced` all funnel through here.").
with_test_bot_advanced_with_dependencies(Router_handler, Session_settings, Dependencies, Handler) ->
    {Client, Calls} = telega@testing@mock:message_client(),
    Config = telega@testing@context:config_with_client(Client),
    case telega@internal@registry:start(~"test_handler") of
        {ok, Reg} ->
            case begin
                _pipe = gleam@otp@factory_supervisor:worker_child(fun telega@bot:start_chat_instance/1),
                _pipe@1 = gleam@otp@factory_supervisor:restart_strategy(_pipe, transient),
                gleam@otp@factory_supervisor:start(_pipe@1)
            end of
                {ok, Chat_factory_started} ->
                    case telega@bot:start(Reg, Config, telega@testing@factory:bot_user(), Router_handler, [], Session_settings, fun(_, _) ->
                        {ok, nil}
                    end, Dependencies, erlang:element(3, Chat_factory_started), begin
                        _record = telega@bot:default_chat_settings(),
                        {chat_settings, none, 5000, none, erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record)}
                    end, none, none) of
                        {ok, Started} ->
                            Handler(erlang:element(3, Started), Calls),
                            _ = telega@internal@registry:stop(Reg),
                            nil;

                        _value ->
                            erlang:error(#{
                                gleam_error => let_assert,
                                message => ~"Pattern match failed, no pattern matched the value.",
                                file => ~"src/telega/testing/handler.gleam",
                                module => ~"telega/testing/handler",
                                function => ~"with_test_bot_advanced_with_dependencies",
                                line => 143,
                                value => _value,
                                start => 5136,
                                'end' => 5671,
                                pattern_start => 5147,
                                pattern_end => 5158
                            })
                    end;

                _value@1 ->
                    erlang:error(#{
                        gleam_error => let_assert,
                        message => ~"Pattern match failed, no pattern matched the value.",
                        file => ~"src/telega/testing/handler.gleam",
                        module => ~"telega/testing/handler",
                        function => ~"with_test_bot_advanced_with_dependencies",
                        line => 138,
                        value => _value@1,
                        start => 4978,
                        'end' => 5132,
                        pattern_start => 4989,
                        pattern_end => 5013
                    })
            end;

        _value@2 ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega/testing/handler.gleam",
                module => ~"telega/testing/handler",
                function => ~"with_test_bot_advanced_with_dependencies",
                line => 137,
                value => _value@2,
                start => 4924,
                'end' => 4975,
                pattern_start => 4935,
                pattern_end => 4942
            })
    end.

-spec with_test_bot_advanced(fun((telega@context:context(CAHR, CAHS, nil), telega@update:update()) -> {ok, telega@context:context(CAHR, CAHS, nil)} | {error, CAHS}), telega@bot:session_settings(CAHR, CAHS), fun((gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil)) -> nil.
-doc(~" Lower-level variant with custom router handler and session settings.").
with_test_bot_advanced(Router_handler, Session_settings, Handler) ->
    with_test_bot_advanced_with_dependencies(Router_handler, Session_settings, nil, Handler).

-spec with_test_bot(telega@router:router(CAHE, any(), nil), fun(() -> CAHE), fun((gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil)) -> nil.
-doc(~" Starts a full bot with router, registry, and actors using a mock client.
 Calls `handler` with the bot subject and API calls subject, then cleans up.

 Use this to test end-to-end update handling with minimal boilerplate.").
with_test_bot(Router, Default_session, Handler) ->
    with_test_bot_advanced(fun(Ctx, Update) ->
        telega@router:handle(Router, Ctx, Update)
    end, telega@testing@context:session_settings(Default_session), Handler).

-spec with_test_bot_with_dependencies(telega@router:router(CAHK, any(), CAHM), fun(() -> CAHK), CAHM, fun((gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:subject(telega@testing@mock:api_call())) -> nil)) -> nil.
-doc(~" Like `with_test_bot`, but for a router whose handlers need injected
 dependencies (`dependencies`). Starts the bot with the given `dependencies` so handlers can
 read services from `ctx.dependencies`.").
with_test_bot_with_dependencies(Router, Default_session, Dependencies, Handler) ->
    with_test_bot_advanced_with_dependencies(fun(Ctx, Update) ->
        telega@router:handle(Router, Ctx, Update)
    end, telega@testing@context:session_settings(Default_session), Dependencies, Handler).

