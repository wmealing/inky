-module(telega@testing@context).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([config/0, config_with_client/1, with_client/2, context_with_all/5, context_with/2, context/1, context_with_dependencies/2, session_settings/1, session_settings_with/2, catch_handler/0]).
-moduledoc(~" Context and config builders for testing.

 Provides functions to create `bot.Context`, `config.Config`,
 and `bot.SessionSettings` with sensible test defaults.

 ```gleam
 import telega/testing/context
 import telega/testing/factory

 let ctx = context.context(session: MySession(count: 0))
 let cfg = context.config()
 ```").

-spec test_fetch_client(any()) -> {ok, gleam@http@response:response(binary())} | {error, telega@error:telega_error()}.
test_fetch_client(_) ->
    {ok, begin
        _pipe = gleam@http@response:new(200),
        gleam@http@response:set_body(_pipe, ~"{\"ok\":true,\"result\":{}}")
    end}.

-spec config() -> telega@internal@config:config().
-doc(~" Creates a test `Config` with a test token and URL.").
config() ->
    telega@internal@config:new(telega@client:new(~"test_token", fun test_fetch_client/1), ~"https://test.example.com", ~"test_webhook", none).

-spec config_with_client(telega@client:telegram_client()) -> telega@internal@config:config().
-doc(~" Creates a test `Config` with the given Telegram client.
 Use this with `mock.message_client()` to get a config that returns valid API responses.").
config_with_client(Client) ->
    Cfg = config(),
    {config, erlang:element(2, Cfg), erlang:element(3, Cfg), erlang:element(4, Cfg), Client}.

-spec with_client(telega@context:context(BXLE, BXLF, BXLG), telega@client:telegram_client()) -> telega@context:context(BXLE, BXLF, BXLG).
-doc(~" The same context, with its API calls going to `client` (usually a
 `telega/testing/mock` client).").
with_client(Ctx, Client) ->
    {context, erlang:element(2, Ctx), erlang:element(3, Ctx), config_with_client(Client), erlang:element(5, Ctx), erlang:element(6, Ctx), erlang:element(7, Ctx), erlang:element(8, Ctx), erlang:element(9, Ctx)}.

-spec context_with_all(BXMD, telega@update:update(), binary(), telega@model@types:user(), BXME) -> telega@context:context(BXMD, any(), BXME).
-doc(~" Creates a `Context` with full customization, including injected `dependencies`.").
context_with_all(Session, Update, Key, Bot_info, Dependencies) ->
    telega@context:new(Key, Update, config(), Session, Dependencies, Bot_info).

-spec context_with(BXLS, telega@update:update()) -> telega@context:context(BXLS, any(), nil).
-doc(~" Creates a `Context` with the given session and update. `dependencies` defaults to `Nil`.").
context_with(Session, Update) ->
    context_with_all(Session, Update, ~"test_chat:123", telega@testing@factory:bot_user(), nil).

-spec context(BXLN) -> telega@context:context(BXLN, any(), nil).
-doc(~" Creates a `Context` with the given session and default update/config.

 `dependencies` defaults to `Nil`. To inject mock services, use `context_with_dependencies`
 (or `context_with_all`).").
context(Session) ->
    context_with(Session, telega@testing@factory:text_update(~"Hello")).

-spec context_with_dependencies(BXLX, BXLY) -> telega@context:context(BXLX, any(), BXLY).
-doc(~" Creates a `Context` with the given session and mock dependencies (services).

 Use this to substitute mocked services in handler tests:
 `context.context_with_dependencies(session: MySession(..), dependencies: MockDependencies(db:, http:))`.").
context_with_dependencies(Session, Dependencies) ->
    context_with_all(Session, telega@testing@factory:text_update(~"Hello"), ~"test_chat:123", telega@testing@factory:bot_user(), Dependencies).

-spec session_settings(fun(() -> BXMJ)) -> telega@bot:session_settings(BXMJ, any()).
-doc(~" Creates `SessionSettings` with a no-op persist and get returning None.").
session_settings(Default) ->
    {session_settings, fun(_, Session) ->
        {ok, Session}
    end, fun(_) ->
        {ok, none}
    end, Default}.

-spec session_settings_with(fun(() -> BXMN), BXMN) -> telega@bot:session_settings(BXMN, any()).
-doc(~" Creates `SessionSettings` where get returns `Some(initial)`.").
session_settings_with(Default, Initial) ->
    {session_settings, fun(_, Session) ->
        {ok, Session}
    end, fun(_) ->
        {ok, {some, Initial}}
    end, Default}.

-spec catch_handler() -> fun((telega@context:context(any(), BXMS, any()), BXMS) -> {ok, nil} | {error, BXMS}).
-doc(~" Creates a no-op catch handler.").
catch_handler() ->
    fun(_, _) ->
        {ok, nil}
    end.

