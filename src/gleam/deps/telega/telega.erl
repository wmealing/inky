-module(telega).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([get_bot_subject_internal/1, get_client_internal/1, is_webhook_path/2, constant_time_compare/2, is_secret_token_valid/2, background_context/3, get_api_config/1, polling/2, new/1, dependencies/2, session/2, router/2, webhook/4, with_catch_handler/2, use_pre_handler/2, with_drop_pending_updates/2, with_max_connections/2, with_ip_address/2, with_allowed_updates/2, with_certificate/2, with_chat_restart_tolerance/3, with_chat_init_timeout/2, with_chat_idle_timeout/2, without_chat_idle_timeout/1, with_chat_hibernate_after/2, without_chat_hibernation/1, with_session_persistence/2, with_session_key/2, with_session_load_error/2, with_media_group_timeout/2, with_on_start/2, with_on_shutdown/2, with_drain_timeout/2, with_max_in_flight/2, with_dead_letters/2, with_signal_handlers/1, with_auto_commands/1, with_command_translations/3, with_command_scopes/2, with_auto_allowed_updates/1, with_extra_allowed_updates/2, shutdown/1, chat_settings/1, start/1, supervised/1, handle_update/2, handle_update_webhook/3, get_me/1, get_session/1, get_dependencies/1, log_context/3, log_info/2, log_error/2, wait_any/4, wait_command/5, wait_commands/5, wait_text/4, wait_hears/5, wait_message/4, wait_callback_query/5, wait_audio/4, wait_video/4, wait_voice/4, wait_photos/4, wait_number/6, wait_email/4, wait_choice/6, wait_for/5, wait_filtered/5, start_polling_default/1, cancel_conversation/2, is_draining/1, health_within/2, health/1, is_healthy/1, health_status_code/1, health_to_json/1, dead_letters/1, replay_dead_letters/1, drop_dead_letter/2, get_supervisor_pid/1]).
-export_type([telega/3, fresh/0, configured/0, mode/0, telega_builder/4, command_scope/0, webhook_response/0, webhook_event/0, health/0, replay_report/0]).
-moduledoc(~" Telega — the Telegram Bot API library for the BEAM.

 This module is the entry point: it builds a bot, starts its supervision
 tree, and hands handlers everything they need through a `Context`.

 ```gleam
 telega.new(api_client)
 |> telega.dependencies(deps)   // optional; must precede `router`
 |> telega.session(settings)    // optional; `Nil` session without it
 |> telega.router(router)
 |> telega.polling(polling.default_settings())  // or `telega.webhook(...)`
 |> telega.start()
 ```

 One constructor, a mode step, one terminal. Bare verbs are the pipeline
 (`dependencies`, `session`, `router`, `polling`, `webhook`,
 `start`, `supervised`); every option is a `with_*`. Coming from 2.x? See
 the [v3 migration guide](docs/migration-v3.html).

 ## Which module do I want?

 | Module | Reach for it when |
 |---|---|
 | [`telega`](telega.html) | building, starting and shutting down the bot; health, dead letters, background contexts |
 | [`telega/router`](telega/router.html) | deciding which handler sees an update — routes, filters, middleware, composition |
 | [`telega/reply`](telega/reply.html) | answering the update you are handling (the shortcut layer over `api`) |
 | [`telega/api`](telega/api.html) | calling any Bot API method directly |
 | [`telega/client`](telega/client.html) | HTTP behaviour: retries, rate limits, transformers, a custom endpoint |
 | [`telega/bot`](telega/bot.html) | pausing a handler mid-run (`wait_*`), sessions, pre-router middleware, chat-instance settings |
 | [`telega/flow/builder`](telega/flow/builder.html) | a persistent, branchy state machine that survives a restart |
 | [`telega/dialog`](telega/dialog.html) | a screen-like UI in one live message: windows, widgets, sub-dialogs |
 | [`telega/keyboard`](telega/keyboard.html) | building reply and inline keyboards, and typed callback payloads |
 | [`telega/format`](telega/format.html) | MarkdownV2/HTML text, or entity-based formatting with no escaping |
 | [`telega/update`](telega/update.html) | inspecting the typed update you were handed |
 | [`telega/store`](telega/store.html) | chat-, user- or bot-wide state that is *not* the session |
 | [`telega/scope`](telega/scope.html) | scratch space that lives exactly as long as one update |
 | [`telega/jobs`](telega/jobs.html) | work the bot does later, in memory or across restarts |
 | [`telega/storage`](telega/storage.html) | wiring a session/flow backend (Postgres, SQLite, Redis, ETS) |
 | [`telega/error`](telega/error.html) | reacting to a failed API call — `error.classify` reads the prose for you |
 | [`telega/telemetry`](telega/telemetry.html) | metrics and tracing for everything above |
 | [`telega/polling`](telega/polling.html) | tuning long polling |
 | [`telega/webhook_reply`](telega/webhook_reply.html) | answering an update inside the webhook HTTP response |
 | [`telega/idempotency`](telega/idempotency.html) | dropping updates Telegram re-delivers |
 | [`telega/roles`](telega/roles.html) | admin/owner checks and guards |
 | [`telega/payments`](telega/payments.html) | invoices, Telegram Stars, pre-checkout and shipping answers |
 | [`telega/inline_mode`](telega/inline_mode.html) | answering inline queries, with pagination |
 | [`telega/media_group`](telega/media_group.html) | sending albums (and receiving them as one update) |
 | [`telega/file`](telega/file.html) | uploading and downloading files |
 | [`telega/broadcast`](telega/broadcast.html) | mass messaging with pacing and delivery reports |
 | [`telega/deep_link`](telega/deep_link.html) | `t.me` start links and their payloads |
 | [`telega/chat_action`](telega/chat_action.html) | keeping \"typing…\" alive through a long handler |
 | [`telega/testing/*`](telega/testing/mock.html) | testing without a network: mock clients, factories, the dialog driver, graph export |

 ## Guides

 [Router](docs/router.html) · [Client](docs/client.html) ·
 [Replies](docs/replies.html) · [Conversation](docs/conversation.html) ·
 [Flows](docs/conversation-flows.html) · [Dialogs](docs/dialogs.html) ·
 [Sessions](docs/session-serialization.html) ·
 [Dependency injection](docs/dependency-injection.html) ·
 [Testing](docs/testing.html) · [Deployment](docs/deployment.html)").

-opaque telega(APIW, APIX, APIY) :: {telega, telega@internal@config:config(), telega@model@types:user(), gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:pid_(), gleam@option:option(gleam@erlang@process:subject(telega@polling:polling_message())), integer(), gleam@option:option(fun(() -> nil)), telega@bot:session_settings(APIW, APIX), fun((telega@update:update()) -> binary()), telega@bot:session_load_error(), APIY, gleam@option:option(integer()), gleam@option:option(telega@dead_letter:dead_letters())}.

-type fresh() :: any().

-type configured() :: any().

-type mode() :: {polling_mode, telega@polling:polling_settings()} | webhook_mode.

-opaque telega_builder(APIZ, APJA, APJB, APJC) :: {telega_builder, telega@internal@config:config(), mode(), gleam@option:option(telega@router:routable(APIZ, APJA, APJB)), telega@bot:session_settings(APIZ, APJA), gleam@option:option(fun((telega@context:context(APIZ, APJA, APJB), APJA) -> {ok, nil} | {error, APJA})), list(fun((telega@bot:pre_context(APJB)) -> telega@bot:pre_router_result())), APJB, gleam@option:option(boolean()), gleam@option:option(integer()), gleam@option:option(binary()), gleam@option:option(list(binary())), gleam@option:option(telega@model@types:file()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), boolean(), gleam@option:option(integer()), boolean(), telega@bot:session_persistence(), gleam@option:option(fun((telega@update:update()) -> binary())), telega@bot:session_load_error(), gleam@option:option(integer()), gleam@option:option(fun((telega(APIZ, APJA, APJB)) -> {ok, nil} | {error, telega@error:telega_error()})), gleam@option:option(fun(() -> nil)), gleam@option:option(integer()), boolean(), boolean(), list(binary()), gleam@option:option(fun((binary(), binary()) -> gleam@option:option(binary()))), list({command_scope(), list(binary())}), list(binary()), boolean(), gleam@option:option(integer()), gleam@option:option(telega@dead_letter:dead_letters())} | {gleam_phantom, APJC}.

-type command_scope() :: private_chats | group_chats | group_administrators | {chat_scope, integer()}.

-type webhook_response() :: empty_response | {json_response, binary()}.

-type webhook_event() :: {reply_claimed, telega@webhook_reply:webhook_reply(), gleam@erlang@process:subject(boolean())} | update_handled.

-type health() :: {healthy, integer(), integer()} | {draining, integer(), integer()} | {overloaded, integer(), integer(), integer()} | unavailable.

-type replay_report() :: {replay_report, integer(), list(binary()), list(binary())}.

-spec get_bot_subject_internal(telega(any(), any(), any())) -> gleam@erlang@process:subject(telega@bot:bot_message()).
-doc(false).
get_bot_subject_internal(Telega) ->
    erlang:element(4, Telega).

-spec get_client_internal(telega(any(), any(), any())) -> telega@client:telegram_client().
-doc(false).
get_client_internal(Telega) ->
    erlang:element(5, erlang:element(2, Telega)).

-spec is_webhook_path(telega(any(), any(), any()), binary()) -> boolean().
-doc(~" Check if a path is the webhook path for the bot.

 Useful if you plan to implement own adapter.").
is_webhook_path(Telega, Path) ->
    erlang:element(3, erlang:element(2, Telega)) =:= Path.

-spec constant_time_compare(binary(), binary()) -> boolean().
-doc(~" Compare two secrets without giving away where they first differ.

 `==` on binaries stops at the first differing byte, so the response time
 reveals how long a shared prefix is and the secret can be guessed one byte
 at a time. Use this in your own webhook adapter for any value an attacker
 gets to retry.").
constant_time_compare(Left, Right) ->
    telega@internal@utils:constant_time_compare(Left, Right).

-spec is_secret_token_valid(telega(any(), any(), any()), binary()) -> boolean().
-doc(~" Check if a secret token is valid.

 Useful if you plan to implement own adapter.").
is_secret_token_valid(Telega, Token) ->
    constant_time_compare(erlang:element(4, erlang:element(2, Telega)), Token).

-spec background_context(telega(APKD, APKE, APKF), integer(), integer()) -> {ok, telega@context:context(APKD, APKE, APKF)} | {error, telega@error:telega_error()}.
-doc(~" Build a `Context` for work happening **outside** an update: a background
 job that finished, a cron tick, a webhook from another service.

 The context carries the same config, injected `dependencies` and bot info a
 handler would see, and the user's persisted session — so a render or a
 `reply.*` call behaves as it does inside an update.

 Two things it cannot carry, because there is no chat instance behind it:

   * `ctx.update` is a placeholder holding only `chat_id`/`from_id`
     (an `UnknownUpdate`). Anything reading the update's content sees
     nothing.
   * `wait_*` and `cancel_conversation_in` have no instance to suspend, so
     they do nothing. Start conversations from a real update.

 Fails when the session cannot be read — same rule as a chat instance start:
 acting on a default here would persist it over the real session.

 ```gleam
 // Refresh a user's open dialog once their export finishes.
 let assert Ok(ctx) = telega.background_context(bot, chat_id:, user_id:)
 let _ = dialog.refresh(ctx, registry, dialog_id: \"export\")
 ```").
background_context(Telega, Chat_id, User_id) ->
    Background = telega@update:background_update(Chat_id, User_id),
    Key = (erlang:element(10, Telega))(Background),
    gleam@result:'try'(case (erlang:element(3, erlang:element(9, Telega)))(Key) of
        {ok, {some, Session}} ->
            {ok, Session};

        {ok, none} ->
            {ok, (erlang:element(4, erlang:element(9, Telega)))()};

        {error, _} ->
            case erlang:element(11, Telega) of
                fail_update ->
                    {error, {bot_handle_update_error, <<"failed to read the session for "/utf8, Key/binary>>}};

                use_default ->
                    {ok, (erlang:element(4, erlang:element(9, Telega)))()};

                read_only ->
                    {ok, (erlang:element(4, erlang:element(9, Telega)))()}
            end
    end, fun(Session@1) ->
        {ok, telega@context:new(Key, Background, erlang:element(2, Telega), Session@1, erlang:element(12, Telega), erlang:element(3, Telega))}
    end).

-spec get_api_config(telega(any(), any(), any())) -> telega@client:telegram_client().
-doc(~" Helper to get the config for API requests.").
get_api_config(Telega) ->
    erlang:element(5, erlang:element(2, Telega)).

-spec nil_session_settings() -> telega@bot:session_settings(nil, any()).
-doc(~" The session settings a bot runs with until it asks for others: nothing is
 stored, and every chat starts from `Nil`.

 This is the *only* nil-session path — a bot that never calls `session`
 simply keeps these.").
nil_session_settings() ->
    {session_settings, fun(_, _) ->
        {ok, nil}
    end, fun(_) ->
        {ok, none}
    end, fun() ->
        nil
    end}.

-spec polling(telega_builder(APNE, APNF, APNG, APNH), telega@polling:polling_settings()) -> telega_builder(APNE, APNF, APNG, APNH).
-doc(~" Receive updates by long polling (the default) with explicit settings.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.polling(polling.PollingSettings(
   ..polling.default_settings(),
   limit: 10,
 ))
 |> telega.start()
 ```

 A builder that calls neither `polling` nor `webhook` polls with
 `polling.default_settings()`.").
polling(Builder, Settings) ->
    {telega_builder, erlang:element(2, Builder), {polling_mode, Settings}, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec new(telega@client:telegram_client()) -> telega_builder(nil, any(), nil, fresh()).
-doc(~" Start building a bot from an API client.

 The client comes from an adapter package like `telega_httpc` or
 `telega_hackney`. The builder starts out in long-polling mode with a `Nil`
 session and no injected dependencies; `polling`, `webhook`, `session` and
 `dependencies` change that.

 ```gleam
 telega.new(api_client)
 |> telega.dependencies(Dependencies(db:, catalog:))
 |> telega.session(session_settings)
 |> telega.router(router)
 |> telega.start()
 ```

 `dependencies` and `session` fix type parameters the router is typed
 against, so they only compile *before* `router` (see `Fresh`).").
new(Api_client) ->
    {telega_builder, telega@internal@config:new(Api_client, ~"https://api.telegram.org", ~"/webhook", none), {polling_mode, telega@polling:default_settings()}, none, nil_session_settings(), none, [], nil, none, none, none, none, none, none, none, none, none, true, none, true, persist_on_change, none, fail_update, none, none, none, none, false, false, [], none, [], [], false, none, none}.

-spec dependencies(telega_builder(APLD, APLE, any(), fresh()), APLK) -> telega_builder(APLD, APLE, APLK, fresh()).
-doc(~" Inject typed, non-persisted dependencies (services) available in every
 handler via `ctx.dependencies` (or `get_dependencies`).

 Use this for things that are not user state and must not be persisted —
 a database pool, an http client, an i18n catalog, configuration. The rule
 of thumb: `session` is the user's state (persisted), `dependencies` is the
 bot's services (set once at startup, never persisted).

 Only callable while the builder is `Fresh`, i.e. before `router` or any
 other handler that is typed against `dependencies`. Calling it later is a
 compile error rather than a silently dropped router.

 ```gleam
 telega.new(api_client)
 |> telega.dependencies(Dependencies(db:, catalog:))
 |> telega.router(router)
 |> telega.start()
 ```").
dependencies(Builder, Dependencies) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), none, erlang:element(5, Builder), none, [], Dependencies, erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), none, erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec session(telega_builder(any(), APLQ, APLR, fresh()), telega@bot:session_settings(APLW, APLQ)) -> telega_builder(APLW, APLQ, APLR, fresh()).
-doc(~" Give the bot a persisted session.

 Without this call the bot runs on the stateless `Nil` session — there is no
 separate \"nil session\" constructor to remember. Storage adapters build the
 settings for you (`storage.session_settings_from_storage` and friends).

 Like `dependencies`, it fixes a type parameter the router is typed against,
 so it only compiles while the builder is `Fresh`.

 ```gleam
 telega.new(api_client)
 |> telega.session(storage.session_settings_from_storage(
   storage:,
   encode: encode_session,
   decode: session_decoder(),
   default: fn() { Session(count: 0) },
 ))
 |> telega.router(router)
 |> telega.start()
 ```").
session(Builder, Settings) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), none, Settings, none, erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), none, erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec configured(telega_builder(APMD, APME, APMF, any())) -> telega_builder(APMD, APME, APMF, configured()).
-doc(~" Mark the builder as carrying handlers typed by `session`/`dependencies`,
 which pins both parameters. Every registration that stores such a handler
 goes through here, so `dependencies` and `session` can no longer be called.").
configured(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec router(telega_builder(APMP, APMQ, APMR, any()), telega@router:router(APMP, APMQ, APMR)) -> telega_builder(APMP, APMQ, APMR, configured()).
-doc(~" Set the router that handles updates.

 This is the primary way to handle updates — build one with `router.new()`
 and register commands, text handlers, middleware on it. For a composition
 built with `router.compose`/`router.branch`, use `router_tree`.").
router(Builder, Router_) ->
    configured({telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), {some, telega@router:routable(Router_)}, erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}).

-spec webhook(telega_builder(APNQ, APNR, APNS, APNT), binary(), binary(), gleam@option:option(binary())) -> telega_builder(APNQ, APNR, APNS, APNT).
-doc(~" Receive updates through a webhook, registered with `setWebhook` on `start`.

 `url` is the public base URL of your server and `path` the route your web
 adapter serves; Telegram is told to POST to `url <> \"/\" <> path`. A
 `secret_token` of `None` generates a random one — adapters compare it for
 you (`is_secret_token_valid`).

 ```gleam
 telega.new(api_client)
 |> telega.webhook(
   url: \"https://bot.example.com\",
   path: \"webhook\",
   secret_token: Some(secret),
 )
 |> telega.router(router)
 |> telega.start()
 ```").
webhook(Builder, Server_url, Webhook_path, Secret_token) ->
    {telega_builder, telega@internal@config:new(erlang:element(5, erlang:element(2, Builder)), telega@internal@utils:normalize_url(Server_url), telega@internal@utils:normalize_webhook_path(Webhook_path), Secret_token), webhook_mode, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_catch_handler(telega_builder(APOD, APOE, APOF, any()), fun((telega@context:context(APOD, APOE, APOF), APOE) -> {ok, nil} | {error, APOE})) -> telega_builder(APOD, APOE, APOF, configured()).
-doc(~" Set the catch handler for system errors (like session persistence failures)
 and [conversation](/docs/conversation) errors.

 This is different from the router's catch handler, which handles route
 errors.").
with_catch_handler(Builder, Catch_handler) ->
    configured({telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), {some, Catch_handler}, erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}).

-spec use_pre_handler(telega_builder(APOS, APOT, APOU, any()), fun((telega@bot:pre_context(APOU)) -> telega@bot:pre_router_result())) -> telega_builder(APOS, APOT, APOU, configured()).
-doc(~" Register a global pre-router middleware ([`bot.PreHandler`](./telega/bot.html#PreHandler)).

 Pre-router middleware runs once per update inside the bot actor, *before*
 routing and before any chat instance is spawned or session loaded. Use it
 for cross-cutting concerns that apply to every update: anti-spam, analytics,
 and update deduplication. Returning `bot.Stop` drops the update before
 routing; `bot.Continue` lets it through to the next pre-handler and the
 router. Handlers run in the order they are registered, and the first `Stop`
 short-circuits the rest. Because they all run sequentially in the single bot
 actor, read-then-write logic (like dedup) is race-free across updates.

 ```gleam
 // Drop updates from a banned chat before they reach any handler.
 telega.new(api_client)
 |> telega.use_pre_handler(fn(pre) {
   case pre.update.chat_id == banned_chat {
     True -> bot.Stop
     False -> bot.proceed()
   }
 })
 |> telega.router(router)

 // Webhook idempotency: drop updates Telegram re-delivers on retry.
 |> telega.use_pre_handler(idempotency.deduplicate(storage:, ttl_ms: 3600_000))
 ```").
use_pre_handler(Builder, Pre_handler) ->
    configured({telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), lists:append(erlang:element(7, Builder), [Pre_handler]), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}).

-spec with_drop_pending_updates(telega_builder(APPF, APPG, APPH, APPI), boolean()) -> telega_builder(APPF, APPG, APPH, APPI).
-doc(~" Drop the updates Telegram accumulated while the bot was down
 (webhook mode).").
with_drop_pending_updates(Builder, Drop) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), {some, Drop}, erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_max_connections(telega_builder(APPR, APPS, APPT, APPU), integer()) -> telega_builder(APPR, APPS, APPT, APPU).
-doc(~" Set the maximum number of simultaneous webhook connections Telegram opens.").
with_max_connections(Builder, Max) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), {some, Max}, erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_ip_address(telega_builder(APQD, APQE, APQF, APQG), binary()) -> telega_builder(APQD, APQE, APQF, APQG).
-doc(~" Set the fixed IP address Telegram sends webhook updates to.").
with_ip_address(Builder, Ip) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), {some, Ip}, erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec warn_unknown_update_kinds(list(binary())) -> nil.
-doc(~" Log every name that is not an update kind of the Bot API version this build
 was generated for.

 The list of valid names is generated from the spec
 (`telega/internal/update_info`), so it is the same list `raw_to_update`
 dispatches on rather than a second hand-written copy.").
warn_unknown_update_kinds(Updates) ->
    gleam@list:each(Updates, fun(Name) ->
        case telega@internal@update_info:is_update_field(Name) of
            true ->
                nil;

            false ->
                telega@internal@log:warning(<<<<<<<<"allowed_updates: \""/utf8, Name/binary>>/binary, "\" is not an update kind of "/utf8>>/binary, "Bot API 10.3"/utf8>>/binary, " — check the spelling, or ignore this if you are on a newer Bot API."/utf8>>)
        end
    end).

-spec with_allowed_updates(telega_builder(APQP, APQQ, APQR, APQS), list(binary())) -> telega_builder(APQP, APQQ, APQR, APQS).
-doc(~" Restrict the update types Telegram sends, by hand.

 Always wins over `with_auto_allowed_updates` — this is the escape hatch for
 when derivation is not what you want. A name this Bot API version does not
 have is kept (Telegram is the authority) but logged, since the usual reason
 for one is a typo that quietly costs the bot an update kind.").
with_allowed_updates(Builder, Updates) ->
    warn_unknown_update_kinds(Updates),
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), {some, Updates}, erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_certificate(telega_builder(APRD, APRE, APRF, APRG), telega@model@types:file()) -> telega_builder(APRD, APRE, APRF, APRG).
-doc(~" Upload a self-signed certificate along with the webhook.").
with_certificate(Builder, Certificate) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), {some, Certificate}, erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_chat_restart_tolerance(telega_builder(APRP, APRQ, APRR, APRS), integer(), integer()) -> telega_builder(APRP, APRQ, APRR, APRS).
-doc(~" Set how tolerant the chat instance factory supervisor is of restarts:
 at most `intensity` restarts within `period` seconds (default: 5 in 10).").
with_chat_restart_tolerance(Builder, Intensity, Period) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), {some, Intensity}, {some, Period}, erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_chat_init_timeout(telega_builder(APSB, APSC, APSD, APSE), integer()) -> telega_builder(APSB, APSC, APSD, APSE).
-doc(~" Set how long (ms) a chat instance may take to start, which includes loading
 its session from storage (default: 10 000).").
with_chat_init_timeout(Builder, Timeout) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), {some, Timeout}, erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_chat_idle_timeout(telega_builder(APSN, APSO, APSP, APSQ), integer()) -> telega_builder(APSN, APSO, APSP, APSQ).
-doc(~" Stop chat instances that have been idle for `timeout` milliseconds.

 One `ChatInstance` process is started per `{chat_id}:{from_id}`, so a bot
 used by many distinct people accumulates one process (plus its session and
 any suspended conversation) per person. They are evicted after half an hour
 of silence by default — `bot.default_chat_idle_timeout` — and this changes
 that bound.

 An instance that has received nothing for that long is deregistered and
 stopped by the bot actor. The next update from that user simply starts a
 fresh instance, which re-reads the session from storage — so nothing
 persisted is lost.

 A pending conversation (`wait_*`) lives only in the instance's memory, so it
 is dropped along with the instance. Pick an idle timeout comfortably larger
 than the conversation timeouts you use.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 // reclaim a user's process after five minutes of silence
 |> telega.with_chat_idle_timeout(1000 * 60 * 5)
 |> telega.start()
 ```").
with_chat_idle_timeout(Builder, Timeout) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), {some, Timeout}, true, erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec without_chat_idle_timeout(telega_builder(APSZ, APTA, APTB, APTC)) -> telega_builder(APSZ, APTA, APTB, APTC).
-doc(~" Keep every chat instance alive for as long as the bot runs.

 This undoes the default half-hour eviction. Only worth it when a bot serves
 a small, known set of chats and wants their in-memory conversations to
 survive any amount of silence — an open-ended process per user is exactly
 how a busy bot runs out of BEAM processes.").
without_chat_idle_timeout(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), false, erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_chat_hibernate_after(telega_builder(APTL, APTM, APTN, APTO), integer()) -> telega_builder(APTL, APTM, APTN, APTO).
-doc(~" Compact a chat instance's heap once it has been quiet for `after`
 milliseconds (default: `bot.default_hibernate_after`, one minute).

 An instance that handled a burst of messages keeps the heap that burst grew
 until it is evicted. One full garbage collection after the chat goes quiet
 gives it back, which for a bot holding many idle instances is the difference
 between kilobytes and tens of kilobytes each.").
with_chat_hibernate_after(Builder, After) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), {some, After}, true, erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec without_chat_hibernation(telega_builder(APTX, APTY, APTZ, APUA)) -> telega_builder(APTX, APTY, APTZ, APUA).
-doc(~" Never compact an idle chat instance's heap.").
without_chat_hibernation(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), false, erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_session_persistence(telega_builder(APUJ, APUK, APUL, APUM), telega@bot:session_persistence()) -> telega_builder(APUJ, APUK, APUL, APUM).
-doc(~" Choose whether a session no handler changed is still written back.

 The default is `bot.PersistOnChange`: a handler that returns the session it
 was given costs no storage write at all, which for a bot whose handlers
 mostly read is most of its writes. Switch to `bot.PersistAlways` when the
 write itself does something you rely on — refreshing an expiry, touching a
 \"last seen\" column.

 ```gleam
 telega.new(api_client)
 |> telega.session(settings)
 |> telega.with_session_persistence(bot.PersistAlways)
 ```").
with_session_persistence(Builder, Persistence) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), Persistence, erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_session_key(telega_builder(APUV, APUW, APUX, APUY), fun((telega@update:update()) -> binary())) -> telega_builder(APUV, APUW, APUX, APUY).
-doc(~" Choose what an update is keyed by — its session *and* the chat instance
 that handles it.

 The default is `bot.default_session_key`: `\"{chat_id}:{from_id}\"`, one
 session per user per chat. `bot.chat_session_key` gives a group one shared
 session (and one instance, so members are serialized through it);
 `bot.user_session_key` follows a user across chats. Anything else is a
 function of the update:

 ```gleam
 // One session per forum topic rather than per chat.
 telega.with_session_key(builder, fn(update) {
   case update.thread_id {
     Some(thread) -> int.to_string(update.chat_id) <> \":t\" <> int.to_string(thread)
     None -> bot.default_session_key(update)
   }
 })
 ```

 Two updates that map to the same key share one process and one session, so
 the key decides both concurrency and isolation. The trade-offs of the
 built-in keys — anonymous group admins, inline-message callbacks, updates
 with no user — are in `docs/session-serialization.md`.").
with_session_key(Builder, Key) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), {some, Key}, erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_session_load_error(telega_builder(APVH, APVI, APVJ, APVK), telega@bot:session_load_error()) -> telega_builder(APVH, APVI, APVJ, APVK).
-doc(~" Choose what happens when the session cannot be read from storage.

 The default is `bot.FailUpdate`: the chat instance refuses to start and the
 update is reported unhandled, because serving it on a default session would
 let the first handler persist that default over the real, still-stored
 data. `bot.ReadOnly` keeps the bot answering while the backend is down
 (handlers run on the default session, every write is skipped with a
 warning); `bot.UseDefault` is the old, lossy behaviour — pick it only when
 losing a session costs less than dropping the update.

 ```gleam
 telega.new(api_client)
 |> telega.session(settings)
 |> telega.with_session_load_error(bot.ReadOnly)
 ```").
with_session_load_error(Builder, Policy) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), Policy, erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_media_group_timeout(telega_builder(APVT, APVU, APVV, APVW), integer()) -> telega_builder(APVT, APVU, APVV, APVW).
-doc(~" Gather the messages of an album into a single `MediaGroupUpdate`.

 Telegram delivers an album as separate messages that share a
 `media_group_id`, so without this setting they arrive one by one on
 `on_photo` / `on_video` / `on_audio` and `router.on_media_group` never
 fires. With it, a chat instance holds them back until `timeout`
 milliseconds pass without another message of the same album (1000 is a
 good starting point) and then routes them together.

 The individual messages are *not* delivered as well — a bot that turns this
 on handles albums in `on_media_group` and single media in `on_photo` and
 friends. Messages that arrive while a `wait_*` conversation is pending are
 left alone, since the waiting handler expects them one at a time.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_media_group_timeout(1000)
 |> telega.start()
 ```").
with_media_group_timeout(Builder, Timeout) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), {some, Timeout}, erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_on_start(telega_builder(APWF, APWG, APWH, any()), fun((telega(APWF, APWG, APWH)) -> {ok, nil} | {error, telega@error:telega_error()})) -> telega_builder(APWF, APWG, APWH, configured()).
-doc(~" Set a hook to run once the bot has fully started.

 Runs after the supervision tree is up and the `Telega` instance is built, so
 you can use it for warming caches, registering commands via the API, etc.
 Returning `Error` aborts startup and tears the supervision tree back down.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_on_start(fn(bot) {
   // register commands, warm caches...
   Ok(Nil)
 })
 |> telega.start()
 ```").
with_on_start(Builder, On_start) ->
    configured({telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), {some, On_start}, erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}).

-spec with_on_shutdown(telega_builder(APWW, APWX, APWY, APWZ), fun(() -> nil)) -> telega_builder(APWW, APWX, APWY, APWZ).
-doc(~" Set a hook to run during `shutdown`, after in-flight updates have drained
 and before the supervision tree is stopped. Use it to release resources
 (close pools, flush buffers, deregister from a service discovery, …).").
with_on_shutdown(Builder, On_shutdown) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), {some, On_shutdown}, erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_drain_timeout(telega_builder(APXI, APXJ, APXK, APXL), integer()) -> telega_builder(APXI, APXJ, APXK, APXL).
-doc(~" Set the maximum time (in milliseconds) `shutdown` waits for in-flight
 updates to finish before forcibly stopping the supervision tree.

 Defaults to 5000ms.").
with_drain_timeout(Builder, Timeout) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), {some, Timeout}, erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_max_in_flight(telega_builder(APXU, APXV, APXW, APXX), integer()) -> telega_builder(APXU, APXV, APXW, APXX).
-doc(~" Cap how much work the bot admits to before it reports itself overloaded.

 The bot actor counts updates currently being handled by chat instances.
 Once that count reaches `limit`, [`health`](#health) answers `Overloaded`
 and the webhook adapters (`telega_wisp`, `telega_mist`) answer `503` — so
 Telegram backs off and redelivers instead of piling more work onto a bot
 that is already behind. Long polling needs no such cap: its worker already
 stops fetching while `limit` updates are in flight.

 Pick it from what the bot can actually keep up with; there is no useful
 default, so without this call overload is never reported.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.webhook(url:, path:, secret_token:)
 |> telega.with_max_in_flight(500)
 |> telega.start()
 ```").
with_max_in_flight(Builder, Limit) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), {some, Limit}, erlang:element(36, Builder)}.

-spec with_dead_letters(telega_builder(APYG, APYH, APYI, APYJ), telega@dead_letter:dead_letters()) -> telega_builder(APYG, APYH, APYI, APYJ).
-doc(~" Keep updates whose chat instance crashed, so a panic costs a log line and
 a stored update instead of the update itself.

 See [`telega/dead_letter`](dead_letter.html) for what is stored and
 [`replay_dead_letters`](#replay_dead_letters) for feeding them back in.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_dead_letters(storage.dead_letters_from_storage(
   storage,
   retention_ms: Some(7 * 24 * 60 * 60 * 1000),
 ))
 |> telega.start()
 ```").
with_dead_letters(Builder, Letters) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), {some, Letters}}.

-spec with_signal_handlers(telega_builder(APYS, APYT, APYU, APYV)) -> telega_builder(APYS, APYT, APYU, APYV).
-doc(~" Install an OS signal handler (SIGTERM) that runs a graceful `shutdown` and
 then halts the VM.

 This makes the bot survive rolling deploys on platforms like fly.io or
 Kubernetes: on SIGTERM the bot stops accepting new updates, drains in-flight
 work (bounded by `with_drain_timeout`), runs the `on_shutdown` hook, and
 stops cleanly. The handler replaces the runtime's default signal behavior.

 Only SIGTERM is handled — BEAM reserves SIGINT for its interactive break
 handler, so it cannot be intercepted this way.").
with_signal_handlers(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), true, erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_auto_commands(telega_builder(APZE, APZF, APZG, APZH)) -> telega_builder(APZE, APZF, APZG, APZH).
-doc(~" Publish the router's commands to Telegram on start.

 Every command registered with `router.on_command_with_description` is sent
 via `setMyCommands` once the bot is up, so the Telegram client shows them in
 the command menu without a manual call. Commands added with plain
 `router.on_command` (no description) are not published.

 For localized descriptions use `with_command_translations` instead — it
 turns this on as well.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_auto_commands()
 |> telega.start()
 ```").
with_auto_commands(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), true, erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_command_translations(telega_builder(APZQ, APZR, APZS, APZT), list(binary()), fun((binary(), binary()) -> gleam@option:option(binary()))) -> telega_builder(APZQ, APZR, APZS, APZT).
-doc(~" Publish localized command descriptions on start.

 Implies `with_auto_commands`: the default-language commands are published
 first, then for every locale in `locales` a `setMyCommands(language_code:)`
 call is made. `translate(command, locale)` supplies the per-language text;
 returning `None` keeps the router's default description for that command.

 `telega_i18n` provides a convenience wrapper that builds `translate` from a
 translation catalog, so you usually call this through it.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_command_translations(
   locales: [\"en\", \"ru\"],
   translate: fn(command, locale) { lookup_description(command, locale) },
 )
 |> telega.start()
 ```").
with_command_translations(Builder, Locales, Translate) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), true, Locales, {some, Translate}, erlang:element(32, Builder), erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_command_scopes(telega_builder(AQAE, AQAF, AQAG, AQAH), list({command_scope(), list(binary())})) -> telega_builder(AQAE, AQAF, AQAG, AQAH).
-doc(~" Publish a different command menu per scope.

 Without this, every command the router describes is offered everywhere —
 which is wrong for most bots that are played in two places at once: the
 personal loop belongs in a DM, and the commands a group does together
 belong in the group. `scopes` names the commands (by name, in the order the
 menu should read) that belong in each one; descriptions still come from the
 router, localized by `with_command_translations` exactly as before.

 The default scope keeps every described command: it is what Telegram falls
 back TO, and a scope you did not publish is answered from it. A command
 name the router does not know is skipped with a warning.

 Implies `with_auto_commands`.

 ```gleam
 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_command_scopes([
   #(telega.PrivateChats, [\"start\", \"hunt\", \"status\", \"help\"]),
   #(telega.GroupChats, [\"clan\", \"raid\", \"help\"]),
 ])
 |> telega.start()
 ```").
with_command_scopes(Builder, Scopes) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), true, erlang:element(30, Builder), erlang:element(31, Builder), Scopes, erlang:element(33, Builder), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec command_scope_to_api(command_scope()) -> telega@model@types:bot_command_scope().
command_scope_to_api(Scope) ->
    case Scope of
        private_chats ->
            {bot_command_scope_all_private_chats_bot_command_scope, {bot_command_scope_all_private_chats, ~"all_private_chats"}};

        group_chats ->
            {bot_command_scope_all_group_chats_bot_command_scope, {bot_command_scope_all_group_chats, ~"all_group_chats"}};

        group_administrators ->
            {bot_command_scope_all_chat_administrators_bot_command_scope, {bot_command_scope_all_chat_administrators, ~"all_chat_administrators"}};

        {chat_scope, Chat_id} ->
            {bot_command_scope_chat_bot_command_scope, {bot_command_scope_chat, ~"chat", {int, Chat_id}}}
    end.

-spec with_auto_allowed_updates(telega_builder(AQAS, AQAT, AQAU, AQAV)) -> telega_builder(AQAS, AQAT, AQAU, AQAV).
-doc(~" Derive `allowed_updates` from the router's registered routes.

 Telegram then sends only the update types the bot actually handles, cutting
 out traffic for routes you never registered. A manual `with_allowed_updates`
 always wins (the escape hatch). If the router has a fallback, custom, or
 filtered route — which can match anything — derivation can't narrow safely
 and falls back to Telegram's default update set.").
with_auto_allowed_updates(Builder) ->
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), erlang:element(33, Builder), true, erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec with_extra_allowed_updates(telega_builder(AQBE, AQBF, AQBG, AQBH), list(binary())) -> telega_builder(AQBE, AQBF, AQBG, AQBH).
-doc(~" Add update types to the auto-derived `allowed_updates`.

 Derivation only sees the *router*. Updates a conversation or a flow waits
 for are invisible to it: a bot whose router registers only commands, but
 whose handlers use `wait_callback`, derives `[\"message\"]` — and then waits
 forever for a `callback_query` Telegram was never asked to send.

 ```gleam
 |> telega.with_auto_allowed_updates()
 |> telega.with_extra_allowed_updates([\"message_reaction\"])
 ```

 Has no effect when derivation already returns \"do not restrict\" (a router
 with a fallback, custom or filtered route), and none when
 `with_allowed_updates` set the list manually.").
with_extra_allowed_updates(Builder, Updates) ->
    warn_unknown_update_kinds(Updates),
    {telega_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder), erlang:element(18, Builder), erlang:element(19, Builder), erlang:element(20, Builder), erlang:element(21, Builder), erlang:element(22, Builder), erlang:element(23, Builder), erlang:element(24, Builder), erlang:element(25, Builder), erlang:element(26, Builder), erlang:element(27, Builder), erlang:element(28, Builder), erlang:element(29, Builder), erlang:element(30, Builder), erlang:element(31, Builder), erlang:element(32, Builder), lists:append(erlang:element(33, Builder), Updates), erlang:element(34, Builder), erlang:element(35, Builder), erlang:element(36, Builder)}.

-spec shutdown(telega(any(), any(), any())) -> nil.
-doc(~" Graceful shutdown with in-flight draining.

 1. Emits `[telega, shutdown, start]`.
 2. Stops intake — for polling, tells the worker to stop fetching updates
    (Telegram re-delivers unconfirmed updates on the next start); for webhook,
    the bot starts rejecting updates and `is_draining` reports `True` so
    adapters can answer `503`.
 3. Waits up to `drain_timeout` for in-flight updates to finish.
 4. Runs the `on_shutdown` hook.
 5. Emits `[telega, shutdown, stop]` with the number of drained updates.
 6. Stops the supervisor, cascading to all children (polling → bot →
    chat_factory).").
shutdown(Telega) ->
    Started_at = erlang:monotonic_time(),
    telega@telemetry:execute([~"telega", ~"shutdown", ~"start"], [{~"system_time", erlang:system_time()}], []),
    case erlang:element(6, Telega) of
        {some, Poller} ->
            telega@polling:stop_worker(Poller);

        none ->
            nil
    end,
    Drained = telega@bot:drain(erlang:element(4, Telega), erlang:element(7, Telega)),
    case erlang:element(8, Telega) of
        {some, On_shutdown} ->
            On_shutdown();

        none ->
            nil
    end,
    Duration = erlang:monotonic_time() - Started_at,
    telega@telemetry:execute([~"telega", ~"shutdown", ~"stop"], [{~"duration", Duration}, {~"drained", gleam@int:max(0, Drained)}], [{~"timed_out", {bool_value, Drained < 0}}]),
    gleam@erlang@process:send_abnormal_exit(erlang:element(5, Telega), erlang:binary_to_atom(~"shutdown")).

-spec install_signal_handlers(telega(any(), any(), any())) -> nil.
install_signal_handlers(Telega) ->
    telega@internal@signal:install(fun(_) ->
        shutdown(Telega),
        erlang:halt(0)
    end).

-spec bot_commands(list({binary(), binary()}), gleam@option:option(fun((binary()) -> gleam@option:option(binary())))) -> list(telega@model@types:bot_command()).
-doc(~" `#(name, default description)` pairs as Bot API commands, with `localize`
 given the chance to replace each description; `None` from it (or no
 localizer at all) keeps the router's own.").
bot_commands(Described, Localize) ->
    gleam@list:map(Described, fun(Pair) ->
        {Command, Fallback} = Pair,
        Description = case Localize of
            none ->
                Fallback;

            {some, Localize@1} ->
                _pipe = Localize@1(Command),
                gleam@option:unwrap(_pipe, Fallback)
        end,
        {bot_command, Command, Description, none}
    end).

-spec publish_command_menu(telega_builder(any(), any(), any(), any()), telega@client:telegram_client(), gleam@option:option(telega@model@types:bot_command_scope()), list({binary(), binary()})) -> {ok, nil} | {error, telega@error:telega_error()}.
-doc(~" One `setMyCommands` for the scope's default language, then one per locale.").
publish_command_menu(Builder, Client, Scope, Described) ->
    Publish = fun(Commands, Language_code) ->
        _pipe = telega@api:set_my_commands(Client, Commands, {some, {bot_command_parameters, Scope, Language_code}}),
        gleam@result:map(_pipe, fun(_) ->
            nil
        end)
    end,
    gleam@result:'try'(Publish(bot_commands(Described, none), none), fun(_) ->
        case erlang:element(31, Builder) of
            none ->
                {ok, nil};

            {some, Translate} ->
                gleam@list:try_each(erlang:element(30, Builder), fun(Locale) ->
                    Publish(bot_commands(Described, {some, fun(_capture) ->
                        Translate(_capture, Locale)
                    end}), {some, Locale})
                end)
        end
    end).

-spec scoped_menu(list({binary(), binary()}), list(binary())) -> list({binary(), binary()}).
-doc(~" One scope's menu, in the order the caller listed it — the menu is read top
 to bottom by a person, so it is their order that matters, not the order the
 routes happened to be registered in. A name no route describes is dropped
 with a warning: it would otherwise be published with no description, or
 silently missing from the menu it was meant for.").
scoped_menu(Described, Names) ->
    gleam@list:filter_map(Names, fun(Name) ->
        case gleam@list:key_find(Described, Name) of
            {ok, Description} ->
                {ok, {Name, Description}};

            {error, _} ->
                telega@internal@log:warning(<<<<<<"command_scopes: \""/utf8, Name/binary>>/binary, "\" is not a command the router describes — register it with "/utf8>>/binary, "`router.on_command_with_description` or drop it from the scope."/utf8>>),
                {error, nil}
        end
    end).

-spec maybe_sync_commands(telega_builder(any(), any(), any(), any()), telega@internal@config:config()) -> {ok, nil} | {error, telega@error:telega_error()}.
-doc(~" Publish the router's described commands via `setMyCommands` when
 `auto_commands` is enabled: the default scope first, then one menu per
 scope named by `with_command_scopes` — each of them a default-language call
 followed by one `setMyCommands(language_code:)` per configured locale.").
maybe_sync_commands(Builder, Config) ->
    gleam@bool:guard(not erlang:element(29, Builder), {ok, nil}, fun() ->
        case erlang:element(4, Builder) of
            none ->
                {ok, nil};

            {some, Routable} ->
                Described = erlang:element(5, Routable),
                gleam@bool:guard(Described =:= [], {ok, nil}, fun() ->
                    Menus = [{none, Described} | gleam@list:map(erlang:element(32, Builder), fun(Scoped) ->
                        {Scope, Names} = Scoped,
                        {{some, command_scope_to_api(Scope)}, scoped_menu(Described, Names)}
                    end)],
                    gleam@list:try_each(Menus, fun(Menu) ->
                        {Scope, Commands} = Menu,
                        publish_command_menu(Builder, erlang:element(5, Config), Scope, Commands)
                    end)
                end)
        end
    end).

-spec session_key(telega_builder(any(), any(), any(), any())) -> fun((telega@update:update()) -> binary()).
session_key(Builder) ->
    gleam@option:unwrap(erlang:element(22, Builder), fun telega@bot:default_session_key/1).

-spec finalize(telega_builder(AQZO, AQZP, AQZQ, any()), telega@internal@config:config(), telega@model@types:user(), gleam@erlang@process:subject(telega@bot:bot_message()), gleam@erlang@process:pid_(), gleam@option:option(gleam@erlang@process:subject(telega@polling:polling_message())), telega@bot:session_settings(AQZO, AQZP)) -> {ok, telega(AQZO, AQZP, AQZQ)} | {error, telega@error:telega_error()}.
-doc(~" Build the `Telega` value, run the `on_start` hook, and install signal
 handlers if requested. Shared by both start modes.").
finalize(Builder, Config, Bot_info, Bot_subject, Supervisor_pid, Poller, Session_settings) ->
    Telega = {telega, Config, Bot_info, Bot_subject, Supervisor_pid, Poller, gleam@option:unwrap(erlang:element(27, Builder), 5000), erlang:element(26, Builder), Session_settings, session_key(Builder), erlang:element(23, Builder), erlang:element(8, Builder), erlang:element(35, Builder), erlang:element(36, Builder)},
    Run_startup = fun() ->
        gleam@result:'try'(maybe_sync_commands(Builder, Config), fun(_) ->
            case erlang:element(25, Builder) of
                {some, On_start} ->
                    On_start(Telega);

                none ->
                    {ok, nil}
            end
        end)
    end,
    gleam@result:'try'(case Run_startup() of
        {ok, _} ->
            {ok, nil};

        {error, E} ->
            gleam@erlang@process:send_abnormal_exit(Supervisor_pid, erlang:binary_to_atom(~"shutdown")),
            {error, E}
    end, fun(_) ->
        case erlang:element(28, Builder) of
            true ->
                install_signal_handlers(Telega);

            false ->
                nil
        end,
        {ok, Telega}
    end).

-spec resolve_allowed_updates(telega_builder(any(), any(), any(), any())) -> gleam@option:option(list(binary())).
-doc(~" Resolve the effective `allowed_updates`. A manual value (via
 `with_allowed_updates`) always wins; otherwise, when `with_auto_allowed_updates`
 is enabled, derive the set from the router. `None` means \"do not restrict\".").
resolve_allowed_updates(Builder) ->
    case erlang:element(12, Builder) of
        {some, _} = Manual ->
            Manual;

        none ->
            case {erlang:element(34, Builder), erlang:element(4, Builder)} of
                {true, {some, Routable}} ->
                    case erlang:element(4, Routable) of
                        [] ->
                            none;

                        Updates ->
                            _pipe = lists:append(Updates, erlang:element(33, Builder)),
                            _pipe@1 = gleam@list:unique(_pipe),
                            _pipe@2 = gleam@list:sort(_pipe@1, fun gleam@string:compare/2),
                            {some, _pipe@2}
                    end;

                {_, _} ->
                    none
            end
    end.

-spec chat_settings(telega_builder(any(), any(), any(), any())) -> telega@bot:chat_settings().
-doc(false).
chat_settings(Builder) ->
    Defaults = telega@bot:default_chat_settings(),
    {chat_settings, case erlang:element(18, Builder) of
        false ->
            none;

        true ->
            {some, gleam@option:unwrap(erlang:element(17, Builder), 1800000)}
    end, gleam@option:unwrap(erlang:element(16, Builder), erlang:element(3, Defaults)), erlang:element(24, Builder), case erlang:element(20, Builder) of
        false ->
            none;

        true ->
            {some, gleam@option:unwrap(erlang:element(19, Builder), 60000)}
    end, erlang:element(21, Builder), session_key(Builder), erlang:element(23, Builder)}.

-spec build_chat_factory_spec(telega_builder(any(), any(), any(), any())) -> {gleam@otp@supervision:child_specification(gleam@otp@factory_supervisor:supervisor(telega@bot:chat_instance_args(AZBK, AZBL, AZBM), gleam@erlang@process:subject(telega@bot:chat_instance_message(AZBK, AZBL, AZBM)))), gleam@erlang@process:name(gleam@otp@factory_supervisor:message(telega@bot:chat_instance_args(AZBK, AZBL, AZBM), gleam@erlang@process:subject(telega@bot:chat_instance_message(AZBK, AZBL, AZBM))))}.
build_chat_factory_spec(Builder) ->
    Intensity = gleam@option:unwrap(erlang:element(14, Builder), 5),
    Period = gleam@option:unwrap(erlang:element(15, Builder), 10),
    Name = gleam_erlang_ffi:new_name(~"telega_chat_factory"),
    Spec = begin
        _pipe = gleam@otp@factory_supervisor:worker_child(fun telega@bot:start_chat_instance/1),
        _pipe@1 = gleam@otp@factory_supervisor:named(_pipe, Name),
        _pipe@2 = gleam@otp@factory_supervisor:restart_strategy(_pipe@1, transient),
        _pipe@3 = gleam@otp@factory_supervisor:restart_tolerance(_pipe@2, Intensity, Period),
        gleam@otp@factory_supervisor:supervised(_pipe@3)
    end,
    {Spec, Name}.

-spec generate_registry_name(binary()) -> binary().
generate_registry_name(Token) ->
    _pipe = Token,
    _pipe@1 = gleam@string:slice(_pipe, 0, 8),
    gleam@string:append(_pipe@1, <<"_"/utf8, (erlang:integer_to_binary(gleam@int:random(1000000)))/binary>>).

-spec boot(telega_builder(AQDG, AQDH, AQDI, any()), telega@model@types:user(), gleam@option:option(telega@polling:polling_settings())) -> {ok, telega(AQDG, AQDH, AQDI)} | {error, telega@error:telega_error()}.
-doc(~" Build and start the supervision tree shared by both modes, adding a polling
 worker when polling settings are given.").
boot(Builder, Bot_info, Polling_settings) ->
    gleam@result:'try'(gleam@option:to_result(erlang:element(4, Builder), {router_error, ~"Router is required. Use router() or router_tree() to set one."}), fun(Routable) ->
        Config = erlang:element(2, Builder),
        Api_client = erlang:element(5, Config),
        Session_settings = erlang:element(5, Builder),
        Router_handler = erlang:element(3, Routable),
        Catch_handler = gleam@option:unwrap(erlang:element(6, Builder), fun(_, Err) ->
            telega@internal@log:error_d(~"Unhandled handler error: ", Err),
            {ok, nil}
        end),
        Registry_name = generate_registry_name(telega@client:get_token(Api_client)),
        gleam@result:'try'(telega@internal@registry:start(Registry_name), fun(Registry) ->
            {Chat_factory_spec, Chat_factory_name} = build_chat_factory_spec(Builder),
            Bot_name = gleam_erlang_ffi:new_name(~"telega_bot"),
            Bot_subject = gleam@erlang@process:named_subject(Bot_name),
            Chat_factory_ref = gleam@otp@factory_supervisor:get_by_name(Chat_factory_name),
            Bot_spec = begin
                _pipe = gleam@otp@supervision:worker(fun() ->
                    telega@bot:start(Registry, Config, Bot_info, Router_handler, erlang:element(7, Builder), Session_settings, Catch_handler, erlang:element(8, Builder), Chat_factory_ref, chat_settings(Builder), erlang:element(36, Builder), {some, Bot_name})
                end),
                gleam@otp@supervision:restart(_pipe, permanent)
            end,
            Tree = begin
                _pipe@1 = gleam@otp@static_supervisor:new(one_for_one),
                _pipe@2 = gleam@otp@static_supervisor:add(_pipe@1, Chat_factory_spec),
                gleam@otp@static_supervisor:add(_pipe@2, Bot_spec)
            end,
            {Tree@1, Poller} = case Polling_settings of
                none ->
                    {Tree, none};

                {some, Settings} ->
                    Poller_name = gleam_erlang_ffi:new_name(~"telega_poller"),
                    Polling_spec = telega@polling:supervised(Api_client, Bot_subject, erlang:element(2, Settings), erlang:element(3, Settings), gleam@option:unwrap(resolve_allowed_updates(Builder), []), erlang:element(4, Settings), erlang:element(5, Settings), Poller_name),
                    {gleam@otp@static_supervisor:add(Tree, Polling_spec), {some, gleam@erlang@process:named_subject(Poller_name)}}
            end,
            gleam@result:'try'(begin
                _pipe@3 = Tree@1,
                _pipe@4 = gleam@otp@static_supervisor:start(_pipe@3),
                gleam@result:map_error(_pipe@4, fun(_value) ->
                    {supervisor_start_error, _value}
                end)
            end, fun(Sup_started) ->
                finalize(Builder, Config, Bot_info, Bot_subject, erlang:element(2, Sup_started), Poller, Session_settings)
            end)
        end)
    end).

-spec fetch_bot_info(telega@client:telegram_client()) -> {ok, telega@model@types:user()} | {error, telega@error:telega_error()}.
-doc(~" Ask Telegram who the bot is, spelling out what a rejected token means.").
fetch_bot_info(Api_client) ->
    _pipe = telega@api:get_me(Api_client),
    gleam@result:map_error(_pipe, fun(Err) ->
        case Err of
            {telegram_api_error, 404, _, _} ->
                {telegram_api_error, 404, ~"Bot not found. Please check that your BOT_TOKEN is valid and the bot exists. Get a valid token from @BotFather on Telegram.", none};

            {telegram_api_error, 401, _, _} ->
                {telegram_api_error, 401, ~"Unauthorized. Your bot token is invalid. Please get a valid token from @BotFather on Telegram.", none};

            _ ->
                Err
        end
    end).

-spec start_polling(telega_builder(AQCR, AQCS, AQCT, any()), telega@polling:polling_settings()) -> {ok, telega(AQCR, AQCS, AQCT)} | {error, telega@error:telega_error()}.
start_polling(Builder, Settings) ->
    gleam@result:'try'(fetch_bot_info(erlang:element(5, erlang:element(2, Builder))), fun(Bot_info) ->
        boot(Builder, Bot_info, {some, Settings})
    end).

-spec start_webhook(telega_builder(AQCE, AQCF, AQCG, any())) -> {ok, telega(AQCE, AQCF, AQCG)} | {error, telega@error:telega_error()}.
start_webhook(Builder) ->
    Api_client = erlang:element(5, erlang:element(2, Builder)),
    gleam@result:'try'(telega@api:set_webhook(Api_client, {set_webhook_parameters, <<<<(erlang:element(2, erlang:element(2, Builder)))/binary, "/"/utf8>>/binary, (erlang:element(3, erlang:element(2, Builder)))/binary>>, erlang:element(13, Builder), erlang:element(10, Builder), erlang:element(11, Builder), resolve_allowed_updates(Builder), erlang:element(9, Builder), {some, erlang:element(4, erlang:element(2, Builder))}}), fun(Is_ok) ->
        gleam@bool:guard(not Is_ok, {error, set_webhook_error}, fun() ->
            gleam@result:'try'(fetch_bot_info(Api_client), fun(Bot_info) ->
                boot(Builder, Bot_info, none)
            end)
        end)
    end).

-spec start(telega_builder(AQBR, AQBS, AQBT, any())) -> {ok, telega(AQBR, AQBS, AQBT)} | {error, telega@error:telega_error()}.
-doc(~" Start the bot.

 Builds the supervision tree (chat instance factory → bot, plus a polling
 worker in polling mode) and, in webhook mode, registers the webhook with
 Telegram. Fails when the router is missing, the token is rejected, or a
 child cannot start.

 ```gleam
 let assert Ok(bot) =
   telega.new(api_client)
   |> telega.router(router)
   |> telega.start()
 ```").
start(Builder) ->
    case erlang:element(3, Builder) of
        webhook_mode ->
            start_webhook(Builder);

        {polling_mode, Settings} ->
            start_polling(Builder, Settings)
    end.

-spec child_started({ok, telega(AQEG, AQEH, AQEI)} | {error, telega@error:telega_error()}) -> {ok, gleam@otp@actor:started(telega(AQEG, AQEH, AQEI))} | {error, gleam@otp@actor:start_error()}.
child_started(Started) ->
    case Started of
        {ok, Telega} ->
            {ok, {started, erlang:element(5, Telega), Telega}};

        {error, E} ->
            {error, {init_failed, telega@error:to_string(E)}}
    end.

-spec supervised(telega_builder(AQDU, AQDV, AQDW, any())) -> gleam@otp@supervision:child_specification(telega(AQDU, AQDV, AQDW)).
-doc(~" Run the bot as a child of your own supervision tree.

 Wraps `start` into a `ChildSpecification`: telega still builds and owns its
 internal `chat factory → bot (→ polling)` tree, but that tree's root becomes
 a child of YOUR supervisor. If the bot tree dies, your supervisor restarts
 it by re-running `start` — `setWebhook` (webhook mode), `getMe` and a fresh
 internal tree.

 Add it after the resources the bot depends on (database pool, caches) —
 with a `RestForOne` strategy a dead dependency restarts the bot too:

 ```gleam
 let bot_ready = process.new_subject()
 let bot_child =
   telega.new(api_client)
   |> telega.webhook(url:, path:, secret_token:)
   |> telega.router(router)
   |> telega.with_on_start(fn(bot) { Ok(process.send(bot_ready, bot)) })
   |> telega.supervised()

 let assert Ok(_) =
   static_supervisor.new(static_supervisor.RestForOne)
   |> static_supervisor.add(db_pool_child)
   |> static_supervisor.add(bot_child)
   |> static_supervisor.start

 // Webhook adapters need the instance — receive it from the hook.
 let assert Ok(bot) = process.receive(bot_ready, within: 10_000)
 ```

 The started `Telega` instance is the child's data; supervisors don't hand
 child data back, so capture it in `with_on_start` as above when you need
 it outside the tree (webhook adapters, manual `shutdown`). Stopping your
 tree stops the bot the standard OTP way (no drain); for a drained stop use
 `shutdown` or `with_signal_handlers`.").
supervised(Builder) ->
    gleam@otp@supervision:supervisor(fun() ->
        child_started(start(Builder))
    end).

-spec handle_update(telega(any(), any(), any()), telega@model@types:update()) -> boolean().
-doc(~" Handle an update.

 This function is useful when you want to handle updates in your own way.").
handle_update(Telega, Raw_update) ->
    Update = telega@update:raw_to_update(Raw_update),
    telega@bot:handle_update(erlang:element(4, Telega), Update).

-spec handle_update_webhook(telega(any(), any(), any()), telega@model@types:update(), integer()) -> webhook_response().
-doc(~" Handle an update, allowing the handler to answer it directly in the
 webhook HTTP response body ([webhook reply](https://core.telegram.org/bots/api#making-requests-when-getting-updates)).

 Waits up to `timeout` ms for the handler to either claim an eligible API
 call (see `telega/webhook_reply`) or finish. On a claim it returns
 `JsonResponse` for the adapter to send back; otherwise `EmptyResponse`.
 After the timeout the handler keeps running in the background and all its
 API calls go over regular HTTP.

 Pick a `timeout` safely below Telegram's webhook timeout — e.g. 5000 ms.
 Adapters expose this as `handle_bot_with_reply`; use this function directly
 only when implementing your own adapter.

 > ⚠️ A claimed call resolves to a synthetic stub in the handler: `True` for
 > boolean methods, a fake `Message` (`message_id: -1`, `date: 0`) for
 > `sendMessage`. Full guide in the `telega/webhook_reply` module docs.").
handle_update_webhook(Telega, Raw_update, Timeout) ->
    Update = telega@update:raw_to_update(Raw_update),
    Envelope = gleam@erlang@process:new_subject(),
    Done = gleam@erlang@process:new_subject(),
    telega@bot:dispatch_update_with_envelope(erlang:element(4, Telega), Update, Done, Envelope),
    Selector = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = gleam@erlang@process:select_map(_pipe, Envelope, fun(Message) ->
            {claim, Reply, Granted} = Message,
            {reply_claimed, Reply, Granted}
        end),
        gleam@erlang@process:select_map(_pipe@1, Done, fun(_) ->
            update_handled
        end)
    end,
    case gleam_erlang_ffi:select(Selector, Timeout) of
        {ok, {reply_claimed, Reply, Granted}} ->
            gleam@erlang@process:send(Granted, true),
            {json_response, telega@webhook_reply:to_response_body(Reply)};

        {ok, update_handled} ->
            empty_response;

        {error, nil} ->
            empty_response
    end.

-spec get_me(telega(any(), any(), any())) -> telega@model@types:user().
-doc(~" Get the bot's information.").
get_me(Telega) ->
    erlang:element(3, Telega).

-spec get_session(telega@context:context(AQFM, any(), any())) -> AQFM.
-doc(~" Get session for the current context.").
get_session(Ctx) ->
    erlang:element(5, Ctx).

-spec get_dependencies(telega@context:context(any(), any(), AQFU)) -> AQFU.
-doc(~" Get the injected dependencies (services) for the current context.

 `dependencies` is set once at bot init via `with_dependencies` and is never persisted.
 See the `session` vs `dependencies` distinction in `with_dependencies`.").
get_dependencies(Ctx) ->
    erlang:element(6, Ctx).

-spec log_metadata(telega@context:context(any(), any(), any()), binary()) -> list({binary(), binary()}).
-doc(~" The structured fields [`log_context`](#log_context) attaches. Everything
 here is already known to the runtime, so a handler never has to thread
 identifiers through its own log messages.").
log_metadata(Ctx, Prefix) ->
    [{~"telega_prefix", Prefix}, {~"chat_id", erlang:integer_to_binary(erlang:element(3, erlang:element(3, Ctx)))}, {~"from_id", erlang:integer_to_binary(erlang:element(2, erlang:element(3, Ctx)))}, {~"update_id", erlang:integer_to_binary(erlang:element(2, telega@update:raw(erlang:element(3, Ctx))))}, {~"session_key", erlang:element(2, Ctx)}].

-spec log_context(telega@context:context(AQFY, AQFZ, AQGA), binary(), fun((telega@context:context(AQFY, AQFZ, AQGA)) -> {ok, telega@context:context(AQFY, AQFZ, AQGA)} | {error, AQFZ})) -> {ok, telega@context:context(AQFY, AQFZ, AQGA)} | {error, AQFZ}.
-doc(~" Run `fun` with a logging context: every log line it writes is prefixed
 with `prefix` and carries the update's identifiers as **structured logger
 metadata**.

 The metadata fields are `telega_prefix`, `chat_id`, `from_id`, `update_id`
 and `session_key`. They are set as Erlang `logger` process metadata, so
 they reach any handler or formatter that reads it — including log lines
 written by libraries that know nothing about telega:

 ```erlang
 %% sys.config
 {kernel, [{logger, [{handler, default, logger_std_h,
   #{formatter => {logger_formatter,
     #{template => [time,\" \",level,\" chat=\",chat_id,\" upd=\",update_id,\" \",msg,\"\\n\"],
       single_line => true}}}}]}]}
 ```

 The previous metadata is restored when `fun` returns, so nested contexts
 stack and unwind.

 ```gleam
 use ctx <- telega.log_context(ctx, \"checkout\")
 telega.log_info(ctx, \"starting\")
 reply.text(ctx, \"One moment…\")
 ```").
log_context(Ctx, Prefix, Fun) ->
    Ctx_with_log = {context, erlang:element(2, Ctx), erlang:element(3, Ctx), erlang:element(4, Ctx), erlang:element(5, Ctx), erlang:element(6, Ctx), {some, Prefix}, erlang:element(8, Ctx), erlang:element(9, Ctx)},
    telega@internal@log:with_metadata(log_metadata(Ctx_with_log, Prefix), fun() ->
        Fun(Ctx_with_log)
    end).

-spec log_info(telega@context:context(any(), any(), any()), binary()) -> nil.
-doc(~" Context helpers for logging").
log_info(Ctx, Message) ->
    case erlang:element(7, Ctx) of
        {some, Prefix} ->
            telega@internal@log:info_d(Prefix, Message);

        none ->
            telega@internal@log:info(Message)
    end.

-spec log_error(telega@context:context(any(), any(), any()), binary()) -> nil.
log_error(Ctx, Message) ->
    case erlang:element(7, Ctx) of
        {some, Prefix} ->
            telega@internal@log:error_d(Prefix, Message);

        none ->
            telega@internal@log:error(Message)
    end.

-spec wait_any(telega@context:context(AQHM, AQHN, AQHO), gleam@option:option(telega@bot:handler(AQHM, AQHN, AQHO)), gleam@option:option(integer()), fun((telega@context:context(AQHM, AQHN, AQHO), telega@update:update()) -> {ok, telega@context:context(AQHM, AQHN, AQHO)} | {error, AQHN})) -> {ok, telega@context:context(AQHM, AQHN, AQHO)} | {error, AQHN}.
-doc(~" Pauses the current chat actor's handler and waits for any update.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_any(Ctx, Handle_else, Timeout, Handler) ->
    telega@bot:wait_handler(Ctx, {handle_all, Handler}, Handle_else, Timeout).

-spec wait_command(telega@context:context(AQIK, AQIL, AQIM), binary(), gleam@option:option(telega@bot:handler(AQIK, AQIL, AQIM)), gleam@option:option(integer()), fun((telega@context:context(AQIK, AQIL, AQIM), telega@update:command()) -> {ok, telega@context:context(AQIK, AQIL, AQIM)} | {error, AQIL})) -> {ok, telega@context:context(AQIK, AQIL, AQIM)} | {error, AQIL}.
-doc(~" Pauses the current chat actor's handler and waits for a specific command.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_command(Ctx, Command, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_command, Command, Continue}, Handle_else, Timeout).

-spec wait_commands(telega@context:context(AQJI, AQJJ, AQJK), list(binary()), gleam@option:option(telega@bot:handler(AQJI, AQJJ, AQJK)), gleam@option:option(integer()), fun((telega@context:context(AQJI, AQJJ, AQJK), telega@update:command()) -> {ok, telega@context:context(AQJI, AQJJ, AQJK)} | {error, AQJJ})) -> {ok, telega@context:context(AQJI, AQJJ, AQJK)} | {error, AQJJ}.
-doc(~" Pauses the current chat actor's handler and waits for one of the specified commands.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_commands(Ctx, Commands, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_commands, Commands, Continue}, Handle_else, Timeout).

-spec wait_text(telega@context:context(AQKH, AQKI, AQKJ), gleam@option:option(telega@bot:handler(AQKH, AQKI, AQKJ)), gleam@option:option(integer()), fun((telega@context:context(AQKH, AQKI, AQKJ), binary()) -> {ok, telega@context:context(AQKH, AQKI, AQKJ)} | {error, AQKI})) -> {ok, telega@context:context(AQKH, AQKI, AQKJ)} | {error, AQKI}.
-doc(~" Pauses the current chat actor's handler and waits for a text message.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_text(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_text, Continue}, Handle_else, Timeout).

-spec wait_hears(telega@context:context(AQLF, AQLG, AQLH), telega@bot:hears(), gleam@option:option(telega@bot:handler(AQLF, AQLG, AQLH)), gleam@option:option(integer()), fun((telega@context:context(AQLF, AQLG, AQLH), binary()) -> {ok, telega@context:context(AQLF, AQLG, AQLH)} | {error, AQLG})) -> {ok, telega@context:context(AQLF, AQLG, AQLH)} | {error, AQLG}.
-doc(~" Pauses the current chat actor's handler and waits for a message that matches the given `Hears`.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_hears(Ctx, Hears, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_hears, Hears, Continue}, Handle_else, Timeout).

-spec wait_message(telega@context:context(AQMD, AQME, AQMF), gleam@option:option(telega@bot:handler(AQMD, AQME, AQMF)), gleam@option:option(integer()), fun((telega@context:context(AQMD, AQME, AQMF), telega@model@types:message()) -> {ok, telega@context:context(AQMD, AQME, AQMF)} | {error, AQME})) -> {ok, telega@context:context(AQMD, AQME, AQMF)} | {error, AQME}.
-doc(~" Pauses the current chat actor's handler and waits for any message.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_message(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_message, Continue}, Handle_else, Timeout).

-spec wait_callback_query(telega@context:context(AQNB, AQNC, AQND), gleam@option:option(telega@bot:callback_query_filter()), gleam@option:option(telega@bot:handler(AQNB, AQNC, AQND)), gleam@option:option(integer()), fun((telega@context:context(AQNB, AQNC, AQND), binary(), binary()) -> {ok, telega@context:context(AQNB, AQNC, AQND)} | {error, AQNC})) -> {ok, telega@context:context(AQNB, AQNC, AQND)} | {error, AQNC}.
-doc(~" Pauses the current chat actor's handler and waits for a callback query.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_callback_query(Ctx, Filter, Handle_else, Timeout, Continue) ->
    case gleam@regexp:from_string(~".*") of
        {ok, Default_re} ->
            Filter_value = gleam@option:unwrap(Filter, {callback_query_filter, Default_re}),
            telega@bot:wait_handler(Ctx, {handle_callback_query, Filter_value, Continue}, Handle_else, Timeout);

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/telega.gleam",
                module => ~"telega",
                function => ~"wait_callback_query",
                line => 1759,
                value => _value,
                start => 68794,
                'end' => 68846,
                pattern_start => 68805,
                pattern_end => 68819
            })
    end.

-spec wait_audio(telega@context:context(AQOA, AQOB, AQOC), gleam@option:option(telega@bot:handler(AQOA, AQOB, AQOC)), gleam@option:option(integer()), fun((telega@context:context(AQOA, AQOB, AQOC), telega@model@types:audio()) -> {ok, telega@context:context(AQOA, AQOB, AQOC)} | {error, AQOB})) -> {ok, telega@context:context(AQOA, AQOB, AQOC)} | {error, AQOB}.
-doc(~" Pauses the current chat actor's handler and waits for an audio message.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_audio(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_audio, Continue}, Handle_else, Timeout).

-spec wait_video(telega@context:context(AQOY, AQOZ, AQPA), gleam@option:option(telega@bot:handler(AQOY, AQOZ, AQPA)), gleam@option:option(integer()), fun((telega@context:context(AQOY, AQOZ, AQPA), telega@model@types:video()) -> {ok, telega@context:context(AQOY, AQOZ, AQPA)} | {error, AQOZ})) -> {ok, telega@context:context(AQOY, AQOZ, AQPA)} | {error, AQOZ}.
-doc(~" Pauses the current chat actor's handler and waits for a video message.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_video(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_video, Continue}, Handle_else, Timeout).

-spec wait_voice(telega@context:context(AQPW, AQPX, AQPY), gleam@option:option(telega@bot:handler(AQPW, AQPX, AQPY)), gleam@option:option(integer()), fun((telega@context:context(AQPW, AQPX, AQPY), telega@model@types:voice()) -> {ok, telega@context:context(AQPW, AQPX, AQPY)} | {error, AQPX})) -> {ok, telega@context:context(AQPW, AQPX, AQPY)} | {error, AQPX}.
-doc(~" Pauses the current chat actor's handler and waits for a voice message.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_voice(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_voice, Continue}, Handle_else, Timeout).

-spec wait_photos(telega@context:context(AQQU, AQQV, AQQW), gleam@option:option(telega@bot:handler(AQQU, AQQV, AQQW)), gleam@option:option(integer()), fun((telega@context:context(AQQU, AQQV, AQQW), list(telega@model@types:photo_size())) -> {ok, telega@context:context(AQQU, AQQV, AQQW)} | {error, AQQV})) -> {ok, telega@context:context(AQQU, AQQV, AQQW)} | {error, AQQV}.
-doc(~" Pauses the current chat actor's handler and waits for photos.
 Other chats and users continue to be handled concurrently.

 See [conversation](/docs/conversation)").
wait_photos(Ctx, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_photos, Continue}, Handle_else, Timeout).

-spec wait_number(telega@context:context(AQRT, AQRU, AQRV), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(telega@bot:handler(AQRT, AQRU, AQRV)), gleam@option:option(integer()), fun((telega@context:context(AQRT, AQRU, AQRV), integer()) -> {ok, telega@context:context(AQRT, AQRU, AQRV)} | {error, AQRU})) -> {ok, telega@context:context(AQRT, AQRU, AQRV)} | {error, AQRU}.
-doc(~" Wait for a number with validation.

 This function waits for user to send text that can be parsed as an integer,
 with optional min/max validation.

 If validation fails and `or` handler is provided, it will be called.
 Otherwise, the function will keep waiting for valid input.

 ## Examples

 ```gleam
 use ctx, age <- wait_number(
   ctx,
   min: Some(0),
   max: Some(120),
   or: Some(bot.HandleText(fn(ctx, invalid) {
     reply.with_text(ctx, \"Please enter age between 0 and 120\")
   })),
   timeout: None,
 )
 ```

 See [conversation](/docs/conversation)").
wait_number(Ctx, Min, Max, Handle_else, Timeout, Continue) ->
    Validation_handler = {handle_text, fun(Ctx@1, Text) ->
        case gleam_stdlib:parse_int(Text) of
            {ok, Number} ->
                Min_ok = case Min of
                    {some, Min_val} ->
                        Number >= Min_val;

                    none ->
                        true
                end,
                Max_ok = case Max of
                    {some, Max_val} ->
                        Number =< Max_val;

                    none ->
                        true
                end,
                case Min_ok andalso Max_ok of
                    true ->
                        Continue(Ctx@1, Number);

                    false ->
                        wait_number(Ctx@1, Min, Max, Handle_else, Timeout, Continue)
                end;

            {error, _} ->
                wait_number(Ctx@1, Min, Max, Handle_else, Timeout, Continue)
        end
    end},
    telega@bot:wait_handler(Ctx, Validation_handler, Handle_else, Timeout).

-spec wait_email(telega@context:context(AQST, AQSU, AQSV), gleam@option:option(telega@bot:handler(AQST, AQSU, AQSV)), gleam@option:option(integer()), fun((telega@context:context(AQST, AQSU, AQSV), binary()) -> {ok, telega@context:context(AQST, AQSU, AQSV)} | {error, AQSU})) -> {ok, telega@context:context(AQST, AQSU, AQSV)} | {error, AQSU}.
-doc(~" Wait for email with validation.

 This function waits for user to send text that matches email pattern.

 If validation fails and `or` handler is provided, it will be called.
 Otherwise, the function will keep waiting for valid input.

 ## Examples

 ```gleam
 use ctx, email <- wait_email(
   ctx,
   or: Some(bot.HandleText(fn(ctx, invalid) {
     reply.with_text(ctx, \"Invalid email format. Try again.\")
   })),
   timeout: None,
 )
 ```

 See [conversation](/docs/conversation)").
wait_email(Ctx, Handle_else, Timeout, Continue) ->
    Email_pattern = ~"^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$",
    Validation_handler = {handle_text, fun(Ctx@1, Text) ->
        case gleam@regexp:from_string(Email_pattern) of
            {ok, Re} ->
                case gleam@regexp:check(Re, Text) of
                    true ->
                        Continue(Ctx@1, Text);

                    false ->
                        wait_email(Ctx@1, Handle_else, Timeout, Continue)
                end;

            {error, _} ->
                Continue(Ctx@1, Text)
        end
    end},
    telega@bot:wait_handler(Ctx, Validation_handler, Handle_else, Timeout).

-spec list_at(list(ARCX), integer()) -> {ok, ARCX} | {error, nil}.
list_at(List, Index) ->
    case {List, Index} of
        {[], _} ->
            {error, nil};

        {[Head | _], 0} ->
            {ok, Head};

        {[_ | Tail], N} ->
            list_at(Tail, N - 1)
    end.

-spec wait_choice_codec() -> telega@keyboard:keyboard_callback_data(integer()).
-doc(~" The codec `wait_choice` packs its buttons with: `choice:<index>`.").
wait_choice_codec() ->
    telega@keyboard:int_callback_data(~"choice").

-spec wait_choice(telega@context:context(AQTR, AQTS, AQTT), binary(), list({binary(), AQTX}), gleam@option:option(telega@bot:handler(AQTR, AQTS, AQTT)), gleam@option:option(integer()), fun((telega@context:context(AQTR, AQTS, AQTT), AQTX) -> {ok, telega@context:context(AQTR, AQTS, AQTT)} | {error, AQTS})) -> {ok, telega@context:context(AQTR, AQTS, AQTT)} | {error, AQTS}.
-doc(~" Wait for user choice from inline keyboard.

 This function sends `text` with an inline keyboard built from `options`
 and waits for user to select one.

 If the prompt cannot be sent (network error, bot blocked, empty `text`),
 the error is logged and the conversation is **not** started: the function
 returns `Ok(ctx)` instead of waiting for a press that can never come.

 ## Examples

 ```gleam
 use ctx, color <- wait_choice(
   ctx,
   text: \"Pick a color\",
   options: [
     #(\"🔴 Red\", Red),
     #(\"🔵 Blue\", Blue),
     #(\"🟢 Green\", Green),
   ],
   or: None,
   timeout: None,
 )
 ```

 See [conversation](/docs/conversation)").
wait_choice(Ctx, Text, Options, Handle_else, Timeout, Continue) ->
    Codec = wait_choice_codec(),
    Buttons = begin
        _pipe = Options,
        gleam@list:index_map(_pipe, fun(Opt, Idx) ->
            {Label, _} = Opt,
            telega@keyboard:inline_raw_callback_button(Label, erlang:element(4, telega@keyboard:pack_callback(Codec, Idx)))
        end)
    end,
    Keyboard = {inline_keyboard_markup, [Buttons], none},
    Send_params = {send_message_parameters, none, {int, erlang:element(3, erlang:element(3, Ctx))}, none, Text, none, none, none, none, none, none, none, none, {some, {send_message_reply_inline_keyboard_markup_parameters, Keyboard}}, none, none, none},
    case telega@api:send_message(erlang:element(5, erlang:element(4, Ctx)), Send_params) of
        {error, Err} ->
            telega@internal@log:error_d(~"wait_choice: failed to send the choice prompt", Err),
            {ok, Ctx};

        {ok, _} ->
            case gleam@regexp:from_string(<<"^"/utf8, (telega@keyboard:callback_data_prefix(Codec))/binary>>) of
                {ok, Ours} ->
                    wait_callback_query(Ctx, {some, {callback_query_filter, Ours}}, Handle_else, Timeout, fun(Ctx@1, Data, _) ->
                        telega@reply:answer_callback_once(Ctx@1),
                        Index = begin
                            _pipe@1 = telega@keyboard:unpack_callback(Data, Codec),
                            gleam@result:map(_pipe@1, fun(Callback) ->
                                erlang:element(2, Callback)
                            end)
                        end,
                        case Index of
                            {ok, Idx} ->
                                case list_at(Options, Idx) of
                                    {ok, {_, Value}} ->
                                        Continue(Ctx@1, Value);

                                    {error, _} ->
                                        wait_choice(Ctx@1, Text, Options, Handle_else, Timeout, Continue)
                                end;

                            {error, _} ->
                                wait_choice(Ctx@1, Text, Options, Handle_else, Timeout, Continue)
                        end
                    end);

                _value ->
                    erlang:error(#{
                        gleam_error => let_assert,
                        message => ~"Pattern match failed, no pattern matched the value.",
                        file => ~"src/telega.gleam",
                        module => ~"telega",
                        function => ~"wait_choice",
                        line => 2035,
                        value => _value,
                        start => 77534,
                        'end' => 77627,
                        pattern_start => 77545,
                        pattern_end => 77553
                    })
            end
    end.

-spec wait_for(telega@context:context(AQUS, AQUT, AQUU), fun((telega@update:update()) -> boolean()), gleam@option:option(telega@bot:handler(AQUS, AQUT, AQUU)), gleam@option:option(integer()), fun((telega@context:context(AQUS, AQUT, AQUU), telega@update:update()) -> {ok, telega@context:context(AQUS, AQUT, AQUU)} | {error, AQUT})) -> {ok, telega@context:context(AQUS, AQUT, AQUU)} | {error, AQUT}.
-doc(~" Wait for update matching custom filter.

 This function waits for any update that passes the provided filter function.

 ## Examples

 ```gleam
 use ctx, photo_update <- wait_for(
   ctx,
   filter: fn(upd) {
     case upd {
       update.PhotoUpdate(..) -> True
       _ -> False
     }
   },
   or: Some(bot.HandleAll(fn(ctx, wrong_update) {
     reply.with_text(ctx, \"Please send a photo\")
   })),
   timeout: Some(60_000),
 )
 ```

 See [conversation](/docs/conversation)").
wait_for(Ctx, Filter, Handle_else, Timeout, Continue) ->
    telega@bot:wait_handler(Ctx, {handle_filtered, Filter, Continue}, Handle_else, Timeout).

-spec wait_filtered(telega@context:context(AQVQ, AQVR, AQVS), telega@router:filter(), gleam@option:option(telega@bot:handler(AQVQ, AQVR, AQVS)), gleam@option:option(integer()), fun((telega@context:context(AQVQ, AQVR, AQVS), telega@update:update()) -> {ok, telega@context:context(AQVQ, AQVR, AQVS)} | {error, AQVR})) -> {ok, telega@context:context(AQVQ, AQVR, AQVS)} | {error, AQVR}.
-doc(~" Pauses the current chat actor's handler and waits for an update that matches
 a composable `router.Filter`.

 Unlike the typed waiters (`wait_text`, `wait_photos`, …) which each listen
 for a single update type, this accepts the router's filter combinators, so a
 single continuation can wait for several types at once. Combine with
 `router.or`/`router.or2` (any), `router.and`/`router.and2` (all) and
 `router.not`:

 ```gleam
 use ctx, upd <- wait_filtered(
   ctx,
   filter: router.or2(router.is_text(), router.has_photo()),
   or: None,
   timeout: None,
 )
 case upd {
   update.TextUpdate(text:, ..) -> // ...
   update.PhotoUpdate(photos:, ..) -> // ...
   _ -> // ...
 }
 ```

 `wait_for` remains the escape hatch for a raw `fn(Update) -> Bool` predicate.").
wait_filtered(Ctx, Filter, Handle_else, Timeout, Continue) ->
    wait_for(Ctx, fun(_capture) ->
        telega@router:matches(Filter, _capture)
    end, Handle_else, Timeout, Continue).

-spec start_polling_default(telega(any(), any(), any())) -> {ok, telega@polling:poller()} | {error, telega@error:telega_error()}.
-doc(~" Start polling with default configuration for a Telega instance.
 This is useful when you want to manually start polling outside the supervision tree.").
start_polling_default(Telega) ->
    telega@polling:start_polling_default(erlang:element(5, erlang:element(2, Telega)), erlang:element(4, Telega)).

-spec cancel_conversation(telega(any(), any(), any()), binary()) -> nil.
-doc(~" Cancel the conversation a chat is currently waiting in.

 `key` is the session key of the chat instance — the `\"{chat_id}:{from_id}\"`
 string available in any handler as `ctx.key`. The pending `wait_*`
 continuation is dropped, so the next update from that chat is routed
 normally again. The chat instance itself and its session are untouched, and
 cancelling a chat that is not waiting for anything does nothing.").
cancel_conversation(Telega, Key) ->
    telega@bot:cancel_conversation_for(erlang:element(4, Telega), Key).

-spec is_draining(telega(any(), any(), any())) -> boolean().
-doc(~" Whether the bot is currently draining and no longer accepting updates.

 Webhook adapters should answer `503` when this is `True` so Telegram retries
 the update after the deploy instead of it being dropped.").
is_draining(Telega) ->
    telega@bot:is_draining(erlang:element(4, Telega)).

-spec health_within(telega(any(), any(), any()), integer()) -> health().
-doc(~" Like [`health`](#health), with an explicit timeout (ms) for the actor's
 reply.").
health_within(Telega, Timeout) ->
    case telega@bot:health(erlang:element(4, Telega), Timeout) of
        none ->
            unavailable;

        {some, {bot_health, Draining, In_flight, Chat_instances}} ->
            case {Draining, erlang:element(13, Telega)} of
                {true, _} ->
                    {draining, In_flight, Chat_instances};

                {false, {some, Max}} when In_flight >= Max ->
                    {overloaded, In_flight, Chat_instances, Max};

                {false, _} ->
                    {healthy, In_flight, Chat_instances}
            end
    end.

-spec health(telega(any(), any(), any())) -> health().
-doc(~" Ask the running bot how it is doing.

 The answer comes from the bot actor's own mailbox, so an actor that has
 died or wedged reports `Unavailable` rather than a stale snapshot — which
 is exactly what a load balancer needs to know.

 ```gleam
 case telega.health(bot) {
   telega.Healthy(..) -> wisp.ok()
   _ -> wisp.response(503)
 }
 ```

 The webhook adapters (`telega_wisp.handle_health`, `telega_mist.handle_health`)
 wrap this into a ready-made `/healthz` endpoint.").
health(Telega) ->
    health_within(Telega, 1000).

-spec is_healthy(health()) -> boolean().
-doc(~" Whether the bot is ready to take another update.").
is_healthy(Health) ->
    case Health of
        {healthy, _, _} ->
            true;

        {draining, _, _} ->
            false;

        {overloaded, _, _, _} ->
            false;

        unavailable ->
            false
    end.

-spec health_status_code(health()) -> integer().
-doc(~" The HTTP status a health endpoint should answer with: `200` when healthy,
 `503` otherwise.").
health_status_code(Health) ->
    case is_healthy(Health) of
        true ->
            200;

        false ->
            503
    end.

-spec health_to_json(health()) -> binary().
-doc(~" A JSON body for a health endpoint:
 `{\"status\":\"healthy\",\"in_flight\":3,\"chat_instances\":41}`.

 `status` is one of `healthy`, `draining`, `overloaded`, `unavailable`.").
health_to_json(Health) ->
    Fields = case Health of
        {healthy, In_flight, Chat_instances} ->
            [{~"status", gleam@json:string(~"healthy")}, {~"in_flight", gleam@json:int(In_flight)}, {~"chat_instances", gleam@json:int(Chat_instances)}];

        {draining, In_flight@1, Chat_instances@1} ->
            [{~"status", gleam@json:string(~"draining")}, {~"in_flight", gleam@json:int(In_flight@1)}, {~"chat_instances", gleam@json:int(Chat_instances@1)}];

        {overloaded, In_flight@2, Chat_instances@2, Max_in_flight} ->
            [{~"status", gleam@json:string(~"overloaded")}, {~"in_flight", gleam@json:int(In_flight@2)}, {~"chat_instances", gleam@json:int(Chat_instances@2)}, {~"max_in_flight", gleam@json:int(Max_in_flight)}];

        unavailable ->
            [{~"status", gleam@json:string(~"unavailable")}]
    end,
    _pipe = gleam@json:object(Fields),
    gleam@json:to_string(_pipe).

-spec configured_dead_letters(telega(any(), any(), any())) -> {ok, telega@dead_letter:dead_letters()} | {error, binary()}.
configured_dead_letters(Telega) ->
    gleam@option:to_result(erlang:element(14, Telega), ~"No dead-letter queue configured. Add one with `telega.with_dead_letters`.").

-spec dead_letters(telega(any(), any(), any())) -> {ok, {list(telega@dead_letter:dead_letter()), list(binary())}} | {error, binary()}.
-doc(~" Read the [dead-letter queue](dead_letter.html) without touching it.

 `Error` when the bot has no queue configured or the backend could not be
 read; the second element of the pair lists entries that would not decode.").
dead_letters(Telega) ->
    gleam@result:'try'(configured_dead_letters(Telega), fun(Letters) ->
        telega@dead_letter:list(Letters)
    end).

-spec replay_dead_letters(telega(any(), any(), any())) -> {ok, replay_report()} | {error, binary()}.
-doc(~" Feed every stored dead letter back through the bot, dropping each entry the
 bot handles.

 Run it once the bug that crashed the handler is fixed — a replayed update
 that crashes again is dead-lettered afresh under the same key, so the queue
 does not grow. Updates are replayed oldest `update_id` first, one at a
 time, and each is routed like an update arriving from Telegram (the same
 routing, the same session), except that the pre-router middleware is
 skipped: it already saw this update the first time, and a dedup
 pre-handler would otherwise drop the replay as a repeat. An update the bot
 declines (`False`) keeps its entry.

 This is deliberately a manual operation: replaying a queue full of updates
 the users have long since moved past is rarely what you want automatically.").
replay_dead_letters(Telega) ->
    gleam@result:'try'(configured_dead_letters(Telega), fun(Letters) ->
        gleam@result:'try'(telega@dead_letter:list(Letters), fun(_use0) ->
            {Found, Unreadable} = _use0,
            {Replayed, Failed} = gleam@list:fold(Found, {0, []}, fun(Acc, Letter) ->
                {Replayed@1, Failed@1} = Acc,
                case telega@bot:replay_update(erlang:element(4, Telega), telega@update:raw_to_update(erlang:element(3, Letter))) of
                    true ->
                        _ = telega@dead_letter:drop(Letters, erlang:element(2, Letter)),
                        {Replayed@1 + 1, Failed@1};

                    false ->
                        {Replayed@1, [erlang:element(2, Letter) | Failed@1]}
                end
            end),
            {ok, {replay_report, Replayed, lists:reverse(Failed), Unreadable}}
        end)
    end).

-spec drop_dead_letter(telega(any(), any(), any()), binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Forget one dead letter by its storage key, without replaying it.").
drop_dead_letter(Telega, Key) ->
    gleam@result:'try'(configured_dead_letters(Telega), fun(Letters) ->
        telega@dead_letter:drop(Letters, Key)
    end).

-spec get_supervisor_pid(telega(any(), any(), any())) -> gleam@erlang@process:pid_().
-doc(~" Get the supervisor PID for the running bot instance.").
get_supervisor_pid(Telega) ->
    erlang:element(5, Telega).

