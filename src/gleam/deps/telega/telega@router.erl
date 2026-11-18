-module(telega@router).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1, name/1, scope/2, matched_route/1, matched_router/1, on_command/3, on_commands/3, on_command_with_description/4, on_text/3, on_any_text/2, on_callback/3, on_callback_data/3, on_photo/2, on_video/2, on_voice/2, on_audio/2, on_media_group/2, on_web_app_data/2, on_edited_message/2, on_channel_post/2, on_edited_channel_post/2, on_business_message/2, on_inline_query/2, on_chosen_inline_result/2, on_shipping_query/2, on_pre_checkout_query/2, on_paid_media_purchase/2, on_poll/2, on_poll_answer/2, on_reaction/2, on_reaction_emoji/3, on_reaction_emojis/3, on_paid_reaction/2, on_reaction_added/2, on_reaction_removed/2, on_reaction_count/2, on_chat_member_updated/2, on_my_chat_member_updated/2, on_chat_join_request/2, on_chat_boost/2, on_removed_chat_boost/2, on_unknown_update/2, on_custom/3, on_filtered/3, filter/2, 'and'/1, and2/2, 'or'/1, or2/2, 'not'/1, is_text/0, text_equals/1, text_starts_with/1, text_contains/1, is_command/0, command_equals/1, from_user/1, from_users/1, in_chat/1, from_chats/1, is_private_chat/0, is_group_chat/0, chat_type/1, has_photo/0, has_video/0, is_media_group/0, has_media/0, is_callback_query/0, callback_data_starts_with/1, matches/2, is_forwarded/0, is_reply/0, in_topic/1, has_entity/1, via_bot/0, via_bot_id/1, is_automatic_forward/0, has_media_spoiler/0, fallback/2, use_middleware/2, with_catch_handler/2, handle/3, merge/2, append/2, branch/3, compose/2, compose_many/1, registered_commands/1, allowed_updates/1, routable/1, with_logging/1, with_filter/2, with_recovery/2, with_rate_limit/3, with_timeout/2]).
-export_type([router/3, branch/3, routable/3, pattern/0, filter/0, route/3]).
-moduledoc(~" # Telega Router

 The router module provides a flexible and composable routing system for Telegram bot updates.
 It allows you to define handlers for different types of messages and organize them into
 logical groups with middleware support, error handling, and composition capabilities.

 ## One type

 A [`Router`](#Router) holds routes, middleware, a catch handler, an
 optional scope — and, through [`append`](#append) and [`branch`](#branch),
 other routers it consults in order when none of its own routes claims an
 update. `telega.router` takes one; it is reduced to a
 [`Routable`](#Routable) internally.

 ## Basic Usage

 ```gleam
 import telega/router
 import telega/update
 import telega/reply

 let router =
   router.new(\"my_bot\")
   |> router.on_command(\"start\", handle_start)
   |> router.on_command(\"help\", handle_help)
   |> router.on_any_text(handle_text)
   |> router.on_photo(handle_photo)
   |> router.fallback(handle_unknown)
 ```

 ## Routing Priority

 Routes are matched in the following priority order:
 1. **Commands** - Exact command matches (e.g., \"/start\", \"/help\")
 2. **Callback Queries** - Callback data patterns
 3. **Custom Routes** - User-defined matchers
 4. **Media Routes** - Photo, video, voice, audio handlers
 5. **Text Routes** - Text pattern matching
 6. **Fallback** - Catch-all handler for unmatched updates

 Within each category, routes are tried in the order they were added,
 with the first matching route handling the update.

 ## Pattern Matching

 Text and callback queries support flexible pattern matching:

 ```gleam
 router
 |> router.on_text(Exact(\"hello\"), handle_hello)
 |> router.on_text(Prefix(\"search:\"), handle_search)
 |> router.on_text(Contains(\"help\"), handle_help_mention)
 |> router.on_text(Suffix(\"?\"), handle_question)

 router
 |> router.on_callback(Prefix(\"page:\"), handle_pagination)
 |> router.on_callback(Exact(\"cancel\"), handle_cancel)
 ```

 ### Typed callback routes

 A [`keyboard.KeyboardCallbackData`](telega/keyboard.html#KeyboardCallbackData)
 factory already knows how to serialize and parse its own payloads.
 `on_callback_data` registers a route for exactly that factory's payloads and
 hands the handler the decoded value — no `unpack_callback` in the handler,
 and a payload that fails to decode never reaches it:

 ```gleam
 let page = keyboard.int_callback_data(\"page\")

 router
 |> router.on_callback_data(page, fn(ctx, query, page_number) {
   // page_number: Int
   reply.with_text(ctx, \"Page \" <> int.to_string(page_number))
 })
 ```

 ## Middleware System

 Middleware allows you to wrap handlers with additional functionality.
 The first middleware added is the outermost one, so it runs first and sees
 the handler's result last:

 ```gleam
 router
 |> router.use_middleware(router.with_logging)     // outermost, runs first
 |> router.use_middleware(auth_middleware)
 |> router.use_middleware(rate_limit_middleware)   // innermost, closest to the handler
 ```

 Middleware wraps whatever handled the update — one of the router's own
 routes, a branch, or the fallback — so middleware added to a composed router
 sees every update it dispatches, including to branches added later.

 Built-in middleware includes:
 - `with_logging` - Logs all update processing
 - `with_filter` - Conditionally processes updates
 - `with_recovery` - Recovers from handler errors

 ## Error Handling

 Routers support catch handlers to gracefully handle errors from routes:

 ```gleam
 router
 |> router.with_catch_handler(fn(error) {
   log.error(\"Route error: \" <> string.inspect(error))
   Error(error)
 })
 ```

 The catch handler receives only the `error` (no context) and must return
 `Result(Context, error)` — log and re-raise with `Error(error)`, or recover
 with a context already in scope.

 Note: The router's catch handler only handles errors from route handlers.
 System-level errors (like session persistence failures) are handled by
 the bot's main catch handler configured via `telega.with_catch_handler`.

 ## Composition

 ### Merging leaves

 `merge` combines two leaf routers into one, with all routes unified.
 Routes from the first router take priority in case of conflicts:

 ```gleam
 let admin_router =
   router.new(\"admin\")
   |> router.on_command(\"ban\", handle_ban)
   |> router.on_command(\"stats\", handle_stats)

 let user_router =
   router.new(\"user\")
   |> router.on_command(\"start\", handle_start)
   |> router.on_command(\"help\", handle_help)

 let main_router = router.merge(admin_router, user_router)
 ```

 ### Composing routers

 `append` adds a router that is tried in order once this one's own routes
 have declined; `branch` adds one that is only consulted when a filter
 matches. Each keeps its own middleware and catch handler:

 ```gleam
 let app =
   router.new(\"app\")
   |> router.branch(router.is_private_chat(), private_router)
   |> router.branch(router.is_group_chat(), group_router)
   |> router.append(shared_router)
   |> router.fallback(handle_unknown)

 telega.new(api_client)
 |> telega.router(app)
 ```

 `compose(a, b)` and `compose_many([a, b, c])` are shorthand for a router
 of unconditional branches.

 ### Scoped leaves

 `scope` restricts a whole leaf to updates matching a predicate. A scoped
 leaf declines out-of-scope updates outright, so the next branch of the tree
 gets its turn:

 ```gleam
 let admin_router =
   router.new(\"admin\")
   |> router.on_command(\"ban\", handle_ban)
   |> router.scope(fn(update) { is_admin(update.from_id) })
 ```

 ## Custom Routes

 For complex routing logic, use custom matchers:

 ```gleam
 router
 |> router.on_custom(
   matcher: fn(update) {
     case update {
       update.TextUpdate(text: t, ..) ->
         string.starts_with(t, \"http://\") || string.starts_with(t, \"https://\")
       _ -> False
     }
   },
   handler: handle_link
 )
 ```

 ## Magic Filters

 The router includes a powerful filter system for creating complex routing conditions:

 ```gleam
 // Simple filters
 router
 |> router.on_filtered(router.is_private_chat(), handle_private)
 |> router.on_filtered(router.from_user(admin_id), handle_admin)

 // Combining filters with AND logic
 router
 |> router.on_filtered(
   router.and2(
     router.is_group_chat(),
     router.text_starts_with(\"!\")
   ),
   handle_group_command
 )

 // Combining multiple filters
 router
 |> router.on_filtered(
   router.and([
     router.is_text(),
     router.from_users([admin1, admin2, admin3]),
     router.not(router.text_starts_with(\"/\"))
   ]),
   handle_admin_text
 )
 ```

 ### Filter reference

 Every filter is a predicate over the **whole update**, so one table covers
 them all. \"Reads\" says where the answer comes from — an update that has no
 such field never matches.

 | Filter | Reads | True when |
 |---|---|---|
 | `is_text()` | update kind | the update is a plain text message |
 | `text_equals(t)` | text | the text is exactly `t` |
 | `text_starts_with(p)` | text | the text starts with `p` |
 | `text_contains(s)` | text | the text contains `s` |
 | `is_command()` | update kind | the update is a command |
 | `command_equals(c)` | command | the command is `c` (leading `/` optional) |
 | `from_user(id)` | `update.from_id` | the sender is `id` |
 | `from_users(ids)` | `update.from_id` | the sender is one of `ids` |
 | `in_chat(id)` | `update.chat_id` | the update happened in chat `id` |
 | `from_chats(ids)` | `update.chat_id` | the chat is one of `ids` |
 | `is_private_chat()` | `update.chat().type_` | the chat is `\"private\"` |
 | `is_group_chat()` | `update.chat().type_` | the chat is `\"group\"` or `\"supergroup\"` |
 | `chat_type(t)` | `update.chat().type_` | the chat type is exactly `t` |
 | `has_photo()` | update kind | the message carries photos |
 | `has_video()` | update kind | the message carries a video |
 | `is_media_group()` | update kind | the update is a buffered album |
 | `has_media()` | update kind | photo, video, voice, audio or album |
 | `is_callback_query()` | update kind | the update is a button press |
 | `callback_data_starts_with(p)` | `query.data` | the callback payload starts with `p` |
 | `is_forwarded()` | `message.forward_origin` | the message was forwarded |
 | `is_reply()` | `message.reply_to_message` | the message replies to another |
 | `in_topic(id)` | `message.message_thread_id` | the message is in forum topic `id` |
 | `has_entity(kind)` | `message.entities` + `caption_entities` | an entity of that type is present (e.g. `\"url\"`, `\"mention\"`) |
 | `via_bot()` | `message.via_bot` | the message was sent through an inline bot |
 | `via_bot_id(id)` | `message.via_bot.id` | it was sent through bot `id` |
 | `is_automatic_forward()` | `message.is_automatic_forward` | a channel post auto-forwarded to its discussion group |
 | `has_media_spoiler()` | `message.has_media_spoiler` | the media is spoiler-covered |

 The message-reading filters use `update.message`, which answers `None` for
 updates that are not about a message (callback queries, inline queries,
 polls, member changes) — those match none of them.

 ## Handler Types

 Different route types receive different handler signatures:

 - `CommandHandler` - Receives the parsed command
 - `TextHandler` - Receives the message text
 - `CallbackHandler` - Receives callback query id and data
 - `CallbackDataHandler` - Receives the callback query and a decoded payload
 - `PhotoHandler` - Receives list of photo sizes
 - `VideoHandler` - Receives video info
 - `VoiceHandler` - Receives voice message info
 - `AudioHandler` - Receives audio file
 - `MediaGroupHandler` - Receives media group ID and list of messages
 - `MessageHandler` - Receives a whole message (edits, channel posts, business messages)
 - `Handler` - Generic handler for any update type
").

-opaque router(AKOB, AKOC, AKOD) :: {router, gleam@dict:dict(binary(), fun((telega@context:context(AKOB, AKOC, AKOD), telega@update:update()) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC})), gleam@dict:dict(binary(), binary()), gleam@dict:dict(binary(), fun((telega@context:context(AKOB, AKOC, AKOD), telega@update:update()) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC})), list(route(AKOB, AKOC, AKOD)), gleam@option:option(fun((telega@context:context(AKOB, AKOC, AKOD), telega@update:update()) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC})), list(fun((fun((telega@context:context(AKOB, AKOC, AKOD), telega@update:update()) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC})) -> fun((telega@context:context(AKOB, AKOC, AKOD), telega@update:update()) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC}))), gleam@option:option(fun((AKOC) -> {ok, telega@context:context(AKOB, AKOC, AKOD)} | {error, AKOC})), gleam@option:option(fun((telega@update:update()) -> boolean())), binary(), list(branch(AKOB, AKOC, AKOD))}.

-type branch(AKOE, AKOF, AKOG) :: {branch, gleam@option:option(filter()), router(AKOE, AKOF, AKOG)}.

-type routable(AKOH, AKOI, AKOJ) :: {routable, binary(), fun((telega@context:context(AKOH, AKOI, AKOJ), telega@update:update()) -> {ok, telega@context:context(AKOH, AKOI, AKOJ)} | {error, AKOI}), list(binary()), list({binary(), binary()})}.

-type pattern() :: {exact, binary()} | {prefix, binary()} | {contains, binary()} | {suffix, binary()}.

-opaque filter() :: {filter, fun((telega@update:update()) -> boolean()), binary()} | {'and', filter(), filter()} | {'or', filter(), filter()} | {'not', filter()}.

-type route(AKOK, AKOL, AKOM) :: {text_pattern_route, pattern(), fun((telega@context:context(AKOK, AKOL, AKOM), binary()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {photo_route, fun((telega@context:context(AKOK, AKOL, AKOM), list(telega@model@types:photo_size())) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {video_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:video()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {voice_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:voice()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {audio_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:audio()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {media_group_route, fun((telega@context:context(AKOK, AKOL, AKOM), binary(), list(telega@model@types:message())) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {web_app_data_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:web_app_data()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {edited_message_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {channel_post_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {edited_channel_post_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {business_message_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {inline_query_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:inline_query()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {chosen_inline_result_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chosen_inline_result()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {shipping_query_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:shipping_query()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {pre_checkout_query_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:pre_checkout_query()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {paid_media_purchase_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:paid_media_purchased()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {poll_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:poll()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {poll_answer_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:poll_answer()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_emoji_route, list(binary()), fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_paid_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_added_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_removed_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {message_reaction_count_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:message_reaction_count_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {chat_member_updated_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chat_member_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {my_chat_member_updated_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chat_member_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {chat_join_request_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chat_join_request()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {chat_boost_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chat_boost_updated()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {removed_chat_boost_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@model@types:chat_boost_removed()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {unknown_update_route, fun((telega@context:context(AKOK, AKOL, AKOM), telega@update:update()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {custom_route, fun((telega@update:update()) -> boolean()), fun((telega@context:context(AKOK, AKOL, AKOM), telega@update:update()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})} | {filtered_route, filter(), fun((telega@context:context(AKOK, AKOL, AKOM), telega@update:update()) -> {ok, telega@context:context(AKOK, AKOL, AKOM)} | {error, AKOL})}.

-spec new(binary()) -> router(any(), any(), any()).
-doc(~" Create a new leaf router").
new(Name) ->
    {router, maps:new(), maps:new(), maps:new(), [], none, [], none, none, Name, []}.

-spec name(router(any(), any(), any())) -> binary().
-doc(~" The router's name, as given to `new` (with `_scoped`/`+` suffixes from
 `scope` and `merge`).").
name(Router) ->
    erlang:element(10, Router).

-spec scope(router(ALVB, ALVC, ALVD), fun((telega@update:update()) -> boolean())) -> router(ALVB, ALVC, ALVD).
-doc(~" Restrict a whole router to updates matching a predicate.

 The predicate is also what `handle` and the tree consult before dispatching,
 so an out-of-scope update is *declined* rather than swallowed: the next
 branch of a tree gets its turn instead of the scoped router eating it.").
scope(Router, Predicate) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), {some, case erlang:element(9, Router) of
        {some, Existing} ->
            fun(Update) ->
                Existing(Update) andalso Predicate(Update)
            end;

        none ->
            Predicate
    end}, <<(erlang:element(10, Router))/binary, "_scoped"/utf8>>, erlang:element(11, Router)}.

-spec matched_route(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(~" The label of the route that handled the current update, as recorded by
 [`handle`](#handle) — `\"command:/start\"`, `\"callback:exact:menu\"`,
 `\"text:exact:hi\"`, `\"photo\"`, `\"fallback\"`, or `\"unmatched\"` when no route
 (and no fallback) claimed it.

 This is what the `route` metadata of the `telega.update.stop` telemetry
 event carries; read it from a middleware or a catch handler to log or
 count by route. `None` outside of routing (a `wait_*` continuation, a
 background context).").
matched_route(Ctx) ->
    _pipe = telega@scope:get(erlang:element(9, Ctx), {key, ~"telega/route"}),
    gleam@option:from_result(_pipe).

-spec matched_router(telega@context:context(any(), any(), any())) -> gleam@option:option(binary()).
-doc(~" The name of the router whose route claimed the current update — the
 branch, for a composed router.").
matched_router(Ctx) ->
    _pipe = telega@scope:get(erlang:element(9, Ctx), {key, ~"telega/router"}),
    gleam@option:from_result(_pipe).

-spec record_match(telega@context:context(any(), any(), any()), binary(), binary()) -> nil.
-doc(~" Record which route claimed the update, for telemetry and for
 [`matched_route`](#matched_route).").
record_match(Ctx, Router_name, Route) ->
    telega@scope:put(erlang:element(9, Ctx), {key, ~"telega/route"}, Route),
    telega@scope:put(erlang:element(9, Ctx), {key, ~"telega/router"}, Router_name).

-spec add_route(router(ALAU, ALAV, ALAW), route(ALAU, ALAV, ALAW)) -> router(ALAU, ALAV, ALAW).
-doc(~" Routes are prepended, so the newest registration is tried first.").
add_route(Router, Route) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), [Route | erlang:element(5, Router)], erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec normalize_command(binary()) -> binary().
-doc(~" Key a command for the lookup table: no leading slash, lower case.

 BotFather only accepts lowercase command names, but a user (or a phone
 keyboard's autocapitalise) can still send `/Start` — matching it
 case-sensitively would drop the command on the floor.").
normalize_command(Command) ->
    _pipe = case gleam_stdlib:string_starts_with(Command, ~"/") of
        true ->
            gleam@string:drop_start(Command, 1);

        false ->
            Command
    end,
    string:lowercase(_pipe).

-spec on_command(router(ALBG, ALBH, ALBI), binary(), fun((telega@context:context(ALBG, ALBH, ALBI), telega@update:command()) -> {ok, telega@context:context(ALBG, ALBH, ALBI)} | {error, ALBH})) -> router(ALBG, ALBH, ALBI).
-doc(~" Add a command handler").
on_command(Router, Command, Handler) ->
    Command_key = normalize_command(Command),
    Wrapped_handler = fun(Ctx, Upd) ->
        case Upd of
            {command_update, _, _, Cmd, _, _} ->
                Handler(Ctx, Cmd);

            _ ->
                {ok, Ctx}
        end
    end,
    {router, gleam@dict:insert(erlang:element(2, Router), Command_key, Wrapped_handler), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec on_commands(router(ALBS, ALBT, ALBU), list(binary()), fun((telega@context:context(ALBS, ALBT, ALBU), telega@update:command()) -> {ok, telega@context:context(ALBS, ALBT, ALBU)} | {error, ALBT})) -> router(ALBS, ALBT, ALBU).
-doc(~" Add multiple commands with same handler").
on_commands(Router, Commands, Handler) ->
    gleam@list:fold(Commands, Router, fun(R, Cmd) ->
        on_command(R, Cmd, Handler)
    end).

-spec on_command_with_description(router(ALCF, ALCG, ALCH), binary(), binary(), fun((telega@context:context(ALCF, ALCG, ALCH), telega@update:command()) -> {ok, telega@context:context(ALCF, ALCG, ALCH)} | {error, ALCG})) -> router(ALCF, ALCG, ALCH).
-doc(~" Add a command handler together with a human-readable description.

 The description is what shows up in the Telegram command menu. When the bot
 is started with `telega.with_auto_commands`, all commands registered this way
 are published via `setMyCommands` automatically, and `telega_i18n` can supply
 per-language variants. The description is ignored for routing — it only feeds
 command auto-synchronization.

 ```gleam
 router
 |> router.on_command_with_description(\"start\", \"Start the bot\", handle_start)
 |> router.on_command_with_description(\"help\", \"Show help\", handle_help)
 ```").
on_command_with_description(Router, Command, Description, Handler) ->
    Key = normalize_command(Command),
    Router@1 = on_command(Router, Command, Handler),
    {router, erlang:element(2, Router@1), gleam@dict:insert(erlang:element(3, Router@1), Key, Description), erlang:element(4, Router@1), erlang:element(5, Router@1), erlang:element(6, Router@1), erlang:element(7, Router@1), erlang:element(8, Router@1), erlang:element(9, Router@1), erlang:element(10, Router@1), erlang:element(11, Router@1)}.

-spec on_text(router(ALCR, ALCS, ALCT), pattern(), fun((telega@context:context(ALCR, ALCS, ALCT), binary()) -> {ok, telega@context:context(ALCR, ALCS, ALCT)} | {error, ALCS})) -> router(ALCR, ALCS, ALCT).
-doc(~" Add a text handler with pattern").
on_text(Router, Pattern, Handler) ->
    add_route(Router, {text_pattern_route, Pattern, Handler}).

-spec on_any_text(router(ALDD, ALDE, ALDF), fun((telega@context:context(ALDD, ALDE, ALDF), binary()) -> {ok, telega@context:context(ALDD, ALDE, ALDF)} | {error, ALDE})) -> router(ALDD, ALDE, ALDF).
-doc(~" Add a handler for any text").
on_any_text(Router, Handler) ->
    on_text(Router, {prefix, ~""}, Handler).

-spec callback_key(pattern()) -> binary().
-doc(~" The `Dict` key a callback pattern is stored under. Every kind carries its
 own tag, `Exact` included: stored under its raw payload instead, an exact
 route whose payload happens to look like a tagged pattern would collide
 with the real thing — `Exact(\"prefix:foo\")` and `Prefix(\"foo\")` shared a
 key, one silently overwrote the other, and the survivor then answered
 payloads it was never registered for. With a tag of its own the two
 namespaces cannot meet, and a payload that repeats a tag
 (`Exact(\"exact:foo\")`) is still distinct from the route it imitates.").
callback_key(Pattern) ->
    case Pattern of
        {exact, Value} ->
            <<"exact:"/utf8, Value/binary>>;

        {prefix, Value@1} ->
            <<"prefix:"/utf8, Value@1/binary>>;

        {contains, Value@2} ->
            <<"contains:"/utf8, Value@2/binary>>;

        {suffix, Value@3} ->
            <<"suffix:"/utf8, Value@3/binary>>
    end.

-spec on_callback(router(ALDP, ALDQ, ALDR), pattern(), fun((telega@context:context(ALDP, ALDQ, ALDR), binary(), binary()) -> {ok, telega@context:context(ALDP, ALDQ, ALDR)} | {error, ALDQ})) -> router(ALDP, ALDQ, ALDR).
-doc(~" Add a callback query handler with pattern").
on_callback(Router, Pattern, Handler) ->
    Key = callback_key(Pattern),
    Wrapped_handler = fun(Ctx, Upd) ->
        case Upd of
            {callback_query_update, _, _, Query, _} ->
                case erlang:element(7, Query) of
                    {some, Data} ->
                        Handler(Ctx, erlang:element(2, Query), Data);

                    none ->
                        {ok, Ctx}
                end;

            _ ->
                {ok, Ctx}
        end
    end,
    {router, erlang:element(2, Router), erlang:element(3, Router), gleam@dict:insert(erlang:element(4, Router), Key, Wrapped_handler), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec on_callback_data(router(ALEB, ALEC, ALED), telega@keyboard:keyboard_callback_data(ALEH), fun((telega@context:context(ALEB, ALEC, ALED), telega@model@types:callback_query(), ALEH) -> {ok, telega@context:context(ALEB, ALEC, ALED)} | {error, ALEC})) -> router(ALEB, ALEC, ALED).
-doc(~" Add a callback route for one `keyboard.KeyboardCallbackData` factory.

 The route matches exactly the payloads that factory builds
 (`Prefix(id <> delimiter)`) and the handler receives the value already
 decoded — no `unpack_callback` boilerplate, and a payload that belongs to
 another factory or fails to deserialize never reaches the handler.

 ```gleam
 let page = keyboard.int_callback_data(\"page\")

 router.new(\"bot\")
 |> router.on_callback_data(page, fn(ctx, _query, page_number) {
   reply.with_text(ctx, \"Page \" <> int.to_string(page_number))
 })
 ```

 A payload the factory rejects leaves the context untouched, so a sibling
 route or the fallback never sees it — register the factory routes you
 expect and a `Prefix` route for anything else.").
on_callback_data(Router, Factory, Handler) ->
    Key = callback_key({prefix, telega@keyboard:callback_data_prefix(Factory)}),
    Wrapped_handler = fun(Ctx, Upd) ->
        case Upd of
            {callback_query_update, _, _, Query, _} ->
                case erlang:element(7, Query) of
                    {some, Payload} ->
                        case telega@keyboard:unpack_callback(Payload, Factory) of
                            {ok, Callback} ->
                                Handler(Ctx, Query, erlang:element(2, Callback));

                            {error, nil} ->
                                {ok, Ctx}
                        end;

                    none ->
                        {ok, Ctx}
                end;

            _ ->
                {ok, Ctx}
        end
    end,
    {router, erlang:element(2, Router), erlang:element(3, Router), gleam@dict:insert(erlang:element(4, Router), Key, Wrapped_handler), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec on_photo(router(ALEQ, ALER, ALES), fun((telega@context:context(ALEQ, ALER, ALES), list(telega@model@types:photo_size())) -> {ok, telega@context:context(ALEQ, ALER, ALES)} | {error, ALER})) -> router(ALEQ, ALER, ALES).
-doc(~" Add handlers for media types").
on_photo(Router, Handler) ->
    add_route(Router, {photo_route, Handler}).

-spec on_video(router(ALFC, ALFD, ALFE), fun((telega@context:context(ALFC, ALFD, ALFE), telega@model@types:video()) -> {ok, telega@context:context(ALFC, ALFD, ALFE)} | {error, ALFD})) -> router(ALFC, ALFD, ALFE).
on_video(Router, Handler) ->
    add_route(Router, {video_route, Handler}).

-spec on_voice(router(ALFO, ALFP, ALFQ), fun((telega@context:context(ALFO, ALFP, ALFQ), telega@model@types:voice()) -> {ok, telega@context:context(ALFO, ALFP, ALFQ)} | {error, ALFP})) -> router(ALFO, ALFP, ALFQ).
on_voice(Router, Handler) ->
    add_route(Router, {voice_route, Handler}).

-spec on_audio(router(ALGA, ALGB, ALGC), fun((telega@context:context(ALGA, ALGB, ALGC), telega@model@types:audio()) -> {ok, telega@context:context(ALGA, ALGB, ALGC)} | {error, ALGB})) -> router(ALGA, ALGB, ALGC).
on_audio(Router, Handler) ->
    add_route(Router, {audio_route, Handler}).

-spec on_media_group(router(ALGM, ALGN, ALGO), fun((telega@context:context(ALGM, ALGN, ALGO), binary(), list(telega@model@types:message())) -> {ok, telega@context:context(ALGM, ALGN, ALGO)} | {error, ALGN})) -> router(ALGM, ALGN, ALGO).
-doc(~" Handle a whole album as one update.

 Only fires when incoming albums are buffered — see
 `telega.with_media_group_timeout`. Without it every photo of an album
 arrives on its own `on_photo`/`on_video`/`on_audio` route.").
on_media_group(Router, Handler) ->
    add_route(Router, {media_group_route, Handler}).

-spec on_web_app_data(router(ALGY, ALGZ, ALHA), fun((telega@context:context(ALGY, ALGZ, ALHA), telega@model@types:web_app_data()) -> {ok, telega@context:context(ALGY, ALGZ, ALHA)} | {error, ALGZ})) -> router(ALGY, ALGZ, ALHA).
-doc(~" Data a Mini App sent with `Telegram.WebApp.sendData`.").
on_web_app_data(Router, Handler) ->
    add_route(Router, {web_app_data_route, Handler}).

-spec on_edited_message(router(ALHK, ALHL, ALHM), fun((telega@context:context(ALHK, ALHL, ALHM), telega@model@types:message()) -> {ok, telega@context:context(ALHK, ALHL, ALHM)} | {error, ALHL})) -> router(ALHK, ALHL, ALHM).
-doc(~" A message the user edited. Telegram does not send these by default —
 `allowed_updates` derivation adds `\"edited_message\"` for you.").
on_edited_message(Router, Handler) ->
    add_route(Router, {edited_message_route, Handler}).

-spec on_channel_post(router(ALHW, ALHX, ALHY), fun((telega@context:context(ALHW, ALHX, ALHY), telega@model@types:message()) -> {ok, telega@context:context(ALHW, ALHX, ALHY)} | {error, ALHX})) -> router(ALHW, ALHX, ALHY).
-doc(~" A post in a channel the bot administers.").
on_channel_post(Router, Handler) ->
    add_route(Router, {channel_post_route, Handler}).

-spec on_edited_channel_post(router(ALII, ALIJ, ALIK), fun((telega@context:context(ALII, ALIJ, ALIK), telega@model@types:message()) -> {ok, telega@context:context(ALII, ALIJ, ALIK)} | {error, ALIJ})) -> router(ALII, ALIJ, ALIK).
-doc(~" An edited channel post.").
on_edited_channel_post(Router, Handler) ->
    add_route(Router, {edited_channel_post_route, Handler}).

-spec on_business_message(router(ALIU, ALIV, ALIW), fun((telega@context:context(ALIU, ALIV, ALIW), telega@model@types:message()) -> {ok, telega@context:context(ALIU, ALIV, ALIW)} | {error, ALIV})) -> router(ALIU, ALIV, ALIW).
-doc(~" A message in a chat connected to the bot's business account.").
on_business_message(Router, Handler) ->
    add_route(Router, {business_message_route, Handler}).

-spec on_inline_query(router(ALJG, ALJH, ALJI), fun((telega@context:context(ALJG, ALJH, ALJI), telega@model@types:inline_query()) -> {ok, telega@context:context(ALJG, ALJH, ALJI)} | {error, ALJH})) -> router(ALJG, ALJH, ALJI).
on_inline_query(Router, Handler) ->
    add_route(Router, {inline_query_route, Handler}).

-spec on_chosen_inline_result(router(ALJS, ALJT, ALJU), fun((telega@context:context(ALJS, ALJT, ALJU), telega@model@types:chosen_inline_result()) -> {ok, telega@context:context(ALJS, ALJT, ALJU)} | {error, ALJT})) -> router(ALJS, ALJT, ALJU).
on_chosen_inline_result(Router, Handler) ->
    add_route(Router, {chosen_inline_result_route, Handler}).

-spec on_shipping_query(router(ALKE, ALKF, ALKG), fun((telega@context:context(ALKE, ALKF, ALKG), telega@model@types:shipping_query()) -> {ok, telega@context:context(ALKE, ALKF, ALKG)} | {error, ALKF})) -> router(ALKE, ALKF, ALKG).
on_shipping_query(Router, Handler) ->
    add_route(Router, {shipping_query_route, Handler}).

-spec on_pre_checkout_query(router(ALKQ, ALKR, ALKS), fun((telega@context:context(ALKQ, ALKR, ALKS), telega@model@types:pre_checkout_query()) -> {ok, telega@context:context(ALKQ, ALKR, ALKS)} | {error, ALKR})) -> router(ALKQ, ALKR, ALKS).
on_pre_checkout_query(Router, Handler) ->
    add_route(Router, {pre_checkout_query_route, Handler}).

-spec on_paid_media_purchase(router(ALLC, ALLD, ALLE), fun((telega@context:context(ALLC, ALLD, ALLE), telega@model@types:paid_media_purchased()) -> {ok, telega@context:context(ALLC, ALLD, ALLE)} | {error, ALLD})) -> router(ALLC, ALLD, ALLE).
-doc(~" A user bought paid media the bot sent with a payload.").
on_paid_media_purchase(Router, Handler) ->
    add_route(Router, {paid_media_purchase_route, Handler}).

-spec on_poll(router(ALLO, ALLP, ALLQ), fun((telega@context:context(ALLO, ALLP, ALLQ), telega@model@types:poll()) -> {ok, telega@context:context(ALLO, ALLP, ALLQ)} | {error, ALLP})) -> router(ALLO, ALLP, ALLQ).
on_poll(Router, Handler) ->
    add_route(Router, {poll_route, Handler}).

-spec on_poll_answer(router(ALMA, ALMB, ALMC), fun((telega@context:context(ALMA, ALMB, ALMC), telega@model@types:poll_answer()) -> {ok, telega@context:context(ALMA, ALMB, ALMC)} | {error, ALMB})) -> router(ALMA, ALMB, ALMC).
on_poll_answer(Router, Handler) ->
    add_route(Router, {poll_answer_route, Handler}).

-spec on_reaction(router(ALMM, ALMN, ALMO), fun((telega@context:context(ALMM, ALMN, ALMO), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALMM, ALMN, ALMO)} | {error, ALMN})) -> router(ALMM, ALMN, ALMO).
-doc(~" Handle any reaction change on a message.").
on_reaction(Router, Handler) ->
    add_route(Router, {message_reaction_route, Handler}).

-spec on_reaction_emoji(router(ALMY, ALMZ, ALNA), binary(), fun((telega@context:context(ALMY, ALMZ, ALNA), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALMY, ALMZ, ALNA)} | {error, ALMZ})) -> router(ALMY, ALMZ, ALNA).
-doc(~" Handle reactions with one specific emoji.").
on_reaction_emoji(Router, Emoji, Handler) ->
    add_route(Router, {message_reaction_emoji_route, [Emoji], Handler}).

-spec on_reaction_emojis(router(ALNK, ALNL, ALNM), list(binary()), fun((telega@context:context(ALNK, ALNL, ALNM), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALNK, ALNL, ALNM)} | {error, ALNL})) -> router(ALNK, ALNL, ALNM).
-doc(~" Handle reactions with any of the given emojis.").
on_reaction_emojis(Router, Emojis, Handler) ->
    add_route(Router, {message_reaction_emoji_route, Emojis, Handler}).

-spec on_paid_reaction(router(ALNX, ALNY, ALNZ), fun((telega@context:context(ALNX, ALNY, ALNZ), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALNX, ALNY, ALNZ)} | {error, ALNY})) -> router(ALNX, ALNY, ALNZ).
-doc(~" Handle paid (star) reactions.").
on_paid_reaction(Router, Handler) ->
    add_route(Router, {message_reaction_paid_route, Handler}).

-spec on_reaction_added(router(ALOJ, ALOK, ALOL), fun((telega@context:context(ALOJ, ALOK, ALOL), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALOJ, ALOK, ALOL)} | {error, ALOK})) -> router(ALOJ, ALOK, ALOL).
-doc(~" Handle only reaction *additions*.").
on_reaction_added(Router, Handler) ->
    add_route(Router, {message_reaction_added_route, Handler}).

-spec on_reaction_removed(router(ALOV, ALOW, ALOX), fun((telega@context:context(ALOV, ALOW, ALOX), telega@model@types:message_reaction_updated()) -> {ok, telega@context:context(ALOV, ALOW, ALOX)} | {error, ALOW})) -> router(ALOV, ALOW, ALOX).
-doc(~" Handle only reaction *removals*.").
on_reaction_removed(Router, Handler) ->
    add_route(Router, {message_reaction_removed_route, Handler}).

-spec on_reaction_count(router(ALPH, ALPI, ALPJ), fun((telega@context:context(ALPH, ALPI, ALPJ), telega@model@types:message_reaction_count_updated()) -> {ok, telega@context:context(ALPH, ALPI, ALPJ)} | {error, ALPI})) -> router(ALPH, ALPI, ALPJ).
-doc(~" Handle anonymous reaction counters in large chats.").
on_reaction_count(Router, Handler) ->
    add_route(Router, {message_reaction_count_route, Handler}).

-spec on_chat_member_updated(router(ALPT, ALPU, ALPV), fun((telega@context:context(ALPT, ALPU, ALPV), telega@model@types:chat_member_updated()) -> {ok, telega@context:context(ALPT, ALPU, ALPV)} | {error, ALPU})) -> router(ALPT, ALPU, ALPV).
-doc(~" Another member's status in a chat changed.").
on_chat_member_updated(Router, Handler) ->
    add_route(Router, {chat_member_updated_route, Handler}).

-spec on_my_chat_member_updated(router(ALQF, ALQG, ALQH), fun((telega@context:context(ALQF, ALQG, ALQH), telega@model@types:chat_member_updated()) -> {ok, telega@context:context(ALQF, ALQG, ALQH)} | {error, ALQG})) -> router(ALQF, ALQG, ALQH).
-doc(~" The bot's own status in a chat changed (blocked, added, promoted).").
on_my_chat_member_updated(Router, Handler) ->
    add_route(Router, {my_chat_member_updated_route, Handler}).

-spec on_chat_join_request(router(ALQR, ALQS, ALQT), fun((telega@context:context(ALQR, ALQS, ALQT), telega@model@types:chat_join_request()) -> {ok, telega@context:context(ALQR, ALQS, ALQT)} | {error, ALQS})) -> router(ALQR, ALQS, ALQT).
on_chat_join_request(Router, Handler) ->
    add_route(Router, {chat_join_request_route, Handler}).

-spec on_chat_boost(router(ALRD, ALRE, ALRF), fun((telega@context:context(ALRD, ALRE, ALRF), telega@model@types:chat_boost_updated()) -> {ok, telega@context:context(ALRD, ALRE, ALRF)} | {error, ALRE})) -> router(ALRD, ALRE, ALRF).
-doc(~" A chat boost was added or changed. The bot must be an administrator.").
on_chat_boost(Router, Handler) ->
    add_route(Router, {chat_boost_route, Handler}).

-spec on_removed_chat_boost(router(ALRP, ALRQ, ALRR), fun((telega@context:context(ALRP, ALRQ, ALRR), telega@model@types:chat_boost_removed()) -> {ok, telega@context:context(ALRP, ALRQ, ALRR)} | {error, ALRQ})) -> router(ALRP, ALRQ, ALRR).
-doc(~" A chat boost was removed.").
on_removed_chat_boost(Router, Handler) ->
    add_route(Router, {removed_chat_boost_route, Handler}).

-spec on_unknown_update(router(ALSB, ALSC, ALSD), fun((telega@context:context(ALSB, ALSC, ALSD), telega@update:update()) -> {ok, telega@context:context(ALSB, ALSC, ALSD)} | {error, ALSC})) -> router(ALSB, ALSC, ALSD).
-doc(~" An update this version of the library cannot interpret: a Bot API kind it
 does not know yet, or one whose payload failed to decode. The handler gets
 the `UnknownUpdate` and can read `update.raw`.

 Registering this route turns off `allowed_updates` narrowing — an update
 kind the library does not know can never be in a derived set.").
on_unknown_update(Router, Handler) ->
    add_route(Router, {unknown_update_route, Handler}).

-spec on_custom(router(ALSN, ALSO, ALSP), fun((telega@update:update()) -> boolean()), fun((telega@context:context(ALSN, ALSO, ALSP), telega@update:update()) -> {ok, telega@context:context(ALSN, ALSO, ALSP)} | {error, ALSO})) -> router(ALSN, ALSO, ALSP).
-doc(~" Route on a hand-written predicate over the whole update.").
on_custom(Router, Matcher, Handler) ->
    add_route(Router, {custom_route, Matcher, Handler}).

-spec on_filtered(router(ALSZ, ALTA, ALTB), filter(), fun((telega@context:context(ALSZ, ALTA, ALTB), telega@update:update()) -> {ok, telega@context:context(ALSZ, ALTA, ALTB)} | {error, ALTA})) -> router(ALSZ, ALTA, ALTB).
-doc(~" Route on a composable `Filter`.").
on_filtered(Router, Filter, Handler) ->
    add_route(Router, {filtered_route, Filter, Handler}).

-spec filter(binary(), fun((telega@update:update()) -> boolean())) -> filter().
-doc(~" Create a filter from a custom function").
filter(Name, Check) ->
    {filter, Check, Name}.

-spec 'and'(list(filter())) -> filter().
-doc(~" Combine filters with AND logic").
'and'(Filters) ->
    case Filters of
        [] ->
            filter(~"always", fun(_) ->
                true
            end);

        [F] ->
            F;

        [F1, F2] ->
            {'and', F1, F2};

        [F1@1 | Rest] ->
            {'and', F1@1, 'and'(Rest)}
    end.

-spec and2(filter(), filter()) -> filter().
-doc(~" Combine two filters with AND logic").
and2(Left, Right) ->
    {'and', Left, Right}.

-spec 'or'(list(filter())) -> filter().
-doc(~" Combine filters with OR logic").
'or'(Filters) ->
    case Filters of
        [] ->
            filter(~"never", fun(_) ->
                false
            end);

        [F] ->
            F;

        [F1, F2] ->
            {'or', F1, F2};

        [F1@1 | Rest] ->
            {'or', F1@1, 'or'(Rest)}
    end.

-spec or2(filter(), filter()) -> filter().
-doc(~" Combine two filters with OR logic").
or2(Left, Right) ->
    {'or', Left, Right}.

-spec 'not'(filter()) -> filter().
-doc(~" Negate a filter").
'not'(F) ->
    {'not', F}.

-spec is_text() -> filter().
-doc(~" Filter for text messages").
is_text() ->
    filter(~"is_text", fun(Update) ->
        case Update of
            {text_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec text_equals(binary()) -> filter().
-doc(~" Filter for text that equals a specific value").
text_equals(Text) ->
    filter(<<"text_equals:"/utf8, Text/binary>>, fun(Update) ->
        case Update of
            {text_update, _, _, T, _, _} ->
                T =:= Text;

            _ ->
                false
        end
    end).

-spec text_starts_with(binary()) -> filter().
-doc(~" Filter for text that starts with a prefix").
text_starts_with(Prefix) ->
    filter(<<"text_starts_with:"/utf8, Prefix/binary>>, fun(Update) ->
        case Update of
            {text_update, _, _, T, _, _} ->
                gleam_stdlib:string_starts_with(T, Prefix);

            _ ->
                false
        end
    end).

-spec text_contains(binary()) -> filter().
-doc(~" Filter for text that contains a substring").
text_contains(Substring) ->
    filter(<<"text_contains:"/utf8, Substring/binary>>, fun(Update) ->
        case Update of
            {text_update, _, _, T, _, _} ->
                gleam_stdlib:contains_string(T, Substring);

            _ ->
                false
        end
    end).

-spec is_command() -> filter().
-doc(~" Filter for commands").
is_command() ->
    filter(~"is_command", fun(Update) ->
        case Update of
            {command_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec command_equals(binary()) -> filter().
-doc(~" Filter for specific command").
command_equals(Cmd) ->
    filter(<<"command:"/utf8, Cmd/binary>>, fun(Update) ->
        case Update of
            {command_update, _, _, Command, _, _} ->
                erlang:element(3, Command) =:= Cmd;

            _ ->
                false
        end
    end).

-spec from_user(integer()) -> filter().
-doc(~" Filter by user ID").
from_user(User_id) ->
    filter(<<"from_user:"/utf8, (gleam@string:inspect(User_id))/binary>>, fun(Update) ->
        erlang:element(2, Update) =:= User_id
    end).

-spec from_users(list(integer())) -> filter().
-doc(~" Filter by multiple user IDs").
from_users(User_ids) ->
    filter(~"from_users", fun(Update) ->
        gleam@list:contains(User_ids, erlang:element(2, Update))
    end).

-spec in_chat(integer()) -> filter().
-doc(~" Filter by chat ID").
in_chat(Chat_id) ->
    filter(<<"in_chat:"/utf8, (gleam@string:inspect(Chat_id))/binary>>, fun(Update) ->
        erlang:element(3, Update) =:= Chat_id
    end).

-spec from_chats(list(integer())) -> filter().
-doc(~" Filter by multiple chat IDs. Matches when the update's chat is one of
 `chat_ids` — a whitelist of chats. Combine with `not` for a blacklist:

 ```gleam
 // Only react in the support chats
 router.on_filtered(router.from_chats([-100_1, -100_2]), handler)

 // React everywhere except the banned chats
 router.on_filtered(router.not(router.from_chats([-100_666])), handler)
 ```").
from_chats(Chat_ids) ->
    filter(~"from_chats", fun(Update) ->
        gleam@list:contains(Chat_ids, erlang:element(3, Update))
    end).

-spec is_private_chat() -> filter().
-doc(~" Filter for private chats.

 Reads the chat's own `type_`, not the sign of `chat_id`: an update that
 happens in no chat at all (an inline query, a poll answer) is not a private
 chat, however its stand-in `chat_id` is keyed.").
is_private_chat() ->
    filter(~"is_private_chat", fun(Upd) ->
        case telega@update:chat(Upd) of
            {some, Chat} ->
                erlang:element(3, Chat) =:= ~"private";

            none ->
                false
        end
    end).

-spec is_group_chat() -> filter().
-doc(~" Filter for group and supergroup chats. Channels are neither — use
 `chat_type` for those.").
is_group_chat() ->
    filter(~"is_group_chat", fun(Upd) ->
        case telega@update:chat(Upd) of
            {some, Chat} ->
                (erlang:element(3, Chat) =:= ~"group") orelse (erlang:element(3, Chat) =:= ~"supergroup");

            none ->
                false
        end
    end).

-spec chat_type(binary()) -> filter().
-doc(~" Filter on the chat's `type_` verbatim: \"private\", \"group\", \"supergroup\" or
 \"channel\". Updates that happen in no chat never match.").
chat_type(Type_) ->
    filter(<<"chat_type:"/utf8, Type_/binary>>, fun(Upd) ->
        case telega@update:chat(Upd) of
            {some, Chat} ->
                erlang:element(3, Chat) =:= Type_;

            none ->
                false
        end
    end).

-spec has_photo() -> filter().
-doc(~" Filter for photo messages").
has_photo() ->
    filter(~"has_photo", fun(Update) ->
        case Update of
            {photo_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec has_video() -> filter().
-doc(~" Filter for video messages").
has_video() ->
    filter(~"has_video", fun(Update) ->
        case Update of
            {video_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec is_media_group() -> filter().
-doc(~" Filter for media group messages").
is_media_group() ->
    filter(~"is_media_group", fun(Update) ->
        case Update of
            {media_group_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec has_media() -> filter().
-doc(~" Filter for media (photo, video, audio, voice)").
has_media() ->
    filter(~"has_media", fun(Update) ->
        case Update of
            {photo_update, _, _, _, _, _} ->
                true;

            {video_update, _, _, _, _, _} ->
                true;

            {audio_update, _, _, _, _, _} ->
                true;

            {voice_update, _, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec is_callback_query() -> filter().
-doc(~" Filter for callback queries").
is_callback_query() ->
    filter(~"is_callback_query", fun(Update) ->
        case Update of
            {callback_query_update, _, _, _, _} ->
                true;

            _ ->
                false
        end
    end).

-spec callback_data_starts_with(binary()) -> filter().
-doc(~" Filter for callback data that starts with prefix").
callback_data_starts_with(Prefix) ->
    filter(<<"callback_data_starts_with:"/utf8, Prefix/binary>>, fun(Update) ->
        case Update of
            {callback_query_update, _, _, Query, _} ->
                case erlang:element(7, Query) of
                    {some, Data} ->
                        gleam_stdlib:string_starts_with(Data, Prefix);

                    none ->
                        false
                end;

            _ ->
                false
        end
    end).

-spec evaluate_filter(filter(), telega@update:update()) -> boolean().
-doc(~" Evaluate a filter against an update").
evaluate_filter(F, Update) ->
    case F of
        {filter, Check, _} ->
            Check(Update);

        {'and', Left, Right} ->
            evaluate_filter(Left, Update) andalso evaluate_filter(Right, Update);

        {'or', Left@1, Right@1} ->
            evaluate_filter(Left@1, Update) orelse evaluate_filter(Right@1, Update);

        {'not', Filter} ->
            not evaluate_filter(Filter, Update)
    end.

-spec matches(filter(), telega@update:update()) -> boolean().
-doc(~" Evaluate a composable `Filter` against an update.

 This is the bridge that lets the filter combinators (`and`/`or`/`not`,
 `is_text`, `has_photo`, …) be reused outside the router — most notably to
 drive `telega.wait_filtered` / `telega.wait_for` in conversations:

 ```gleam
 use ctx, upd <- telega.wait_for(
   ctx,
   filter: router.matches(router.or2(router.is_text(), router.has_photo()), _),
   or: None,
   timeout: None,
 )
 ```").
matches(Filter, Update) ->
    evaluate_filter(Filter, Update).

-spec on_message(binary(), fun((telega@model@types:message()) -> boolean())) -> filter().
-doc(~" Build a filter over the update's message, `False` when there is none.").
on_message(Name, Check) ->
    {filter, fun(Upd) ->
        case telega@update:message(Upd) of
            {some, Message} ->
                Check(Message);

            none ->
                false
        end
    end, Name}.

-spec is_forwarded() -> filter().
-doc(~" The message was forwarded from somewhere else.").
is_forwarded() ->
    on_message(~"is_forwarded", fun(Message) ->
        gleam@option:is_some(erlang:element(16, Message))
    end).

-spec is_reply() -> filter().
-doc(~" The message is a reply to another message.").
is_reply() ->
    on_message(~"is_reply", fun(Message) ->
        gleam@option:is_some(erlang:element(19, Message))
    end).

-spec in_topic(integer()) -> filter().
-doc(~" The message belongs to the given forum topic / message thread.").
in_topic(Thread_id) ->
    on_message(<<"in_topic:"/utf8, (erlang:integer_to_binary(Thread_id))/binary>>, fun(Message) ->
        erlang:element(3, Message) =:= {some, Thread_id}
    end).

-spec has_entity(binary()) -> filter().
-doc(~" The message carries an entity of the given type — `\"url\"`, `\"mention\"`,
 `\"hashtag\"`, `\"bot_command\"`, `\"spoiler\"`, … Both the text entities and the
 caption entities are searched, so a captioned photo with a link matches
 `has_entity(\"url\")` the same way a text message does.").
has_entity(Kind) ->
    on_message(<<"has_entity:"/utf8, Kind/binary>>, fun(Message) ->
        Entities = lists:append(gleam@option:unwrap(erlang:element(36, Message), []), gleam@option:unwrap(erlang:element(53, Message), [])),
        gleam@list:any(Entities, fun(Entity) ->
            erlang:element(2, Entity) =:= Kind
        end)
    end).

-spec via_bot() -> filter().
-doc(~" The message was sent through an inline bot.").
via_bot() ->
    on_message(~"via_bot", fun(Message) ->
        gleam@option:is_some(erlang:element(25, Message))
    end).

-spec via_bot_id(integer()) -> filter().
-doc(~" The message was sent through the inline bot with this id.").
via_bot_id(Bot_id) ->
    on_message(<<"via_bot_id:"/utf8, (erlang:integer_to_binary(Bot_id))/binary>>, fun(Message) ->
        case erlang:element(25, Message) of
            {some, Bot} ->
                erlang:element(2, Bot) =:= Bot_id;

            none ->
                false
        end
    end).

-spec is_automatic_forward() -> filter().
-doc(~" A channel post automatically forwarded to the linked discussion group.").
is_automatic_forward() ->
    on_message(~"is_automatic_forward", fun(Message) ->
        erlang:element(18, Message) =:= {some, true}
    end).

-spec has_media_spoiler() -> filter().
-doc(~" The message's media is covered by a spoiler animation.").
has_media_spoiler() ->
    on_message(~"has_media_spoiler", fun(Message) ->
        erlang:element(55, Message) =:= {some, true}
    end).

-spec fallback(router(ALTP, ALTQ, ALTR), fun((telega@context:context(ALTP, ALTQ, ALTR), telega@update:update()) -> {ok, telega@context:context(ALTP, ALTQ, ALTR)} | {error, ALTQ})) -> router(ALTP, ALTQ, ALTR).
-doc(~" Set fallback handler for unmatched updates").
fallback(Router, Handler) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), {some, Handler}, erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec use_middleware(router(ALUB, ALUC, ALUD), fun((fun((telega@context:context(ALUB, ALUC, ALUD), telega@update:update()) -> {ok, telega@context:context(ALUB, ALUC, ALUD)} | {error, ALUC})) -> fun((telega@context:context(ALUB, ALUC, ALUD), telega@update:update()) -> {ok, telega@context:context(ALUB, ALUC, ALUD)} | {error, ALUC}))) -> router(ALUB, ALUC, ALUD).
-doc(~" Add middleware to the router. The first middleware added is the outermost
 one: it runs first and sees the handler's result last.").
use_middleware(Router, Middleware) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), [Middleware | erlang:element(7, Router)], erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec with_catch_handler(router(ALUN, ALUO, ALUP), fun((ALUO) -> {ok, telega@context:context(ALUN, ALUO, ALUP)} | {error, ALUO})) -> router(ALUN, ALUO, ALUP).
-doc(~" Add a catch handler to the router that handles errors from all routes").
with_catch_handler(Router, Catch_handler) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), {some, Catch_handler}, erlang:element(9, Router), erlang:element(10, Router), erlang:element(11, Router)}.

-spec in_scope(router(any(), any(), any()), telega@update:update()) -> boolean().
-doc(~" Whether this router's scope admits the update.").
in_scope(Router, Update) ->
    case erlang:element(9, Router) of
        {some, Predicate} ->
            Predicate(Update);

        none ->
            true
    end.

-spec reaction_type_equals(telega@model@types:reaction_type(), telega@model@types:reaction_type()) -> boolean().
-doc(~" Check if two reaction types are equal").
reaction_type_equals(A, B) ->
    case {A, B} of
        {{reaction_type_emoji_reaction_type, A_inner}, {reaction_type_emoji_reaction_type, B_inner}} ->
            erlang:element(3, A_inner) =:= erlang:element(3, B_inner);

        {{reaction_type_custom_emoji_reaction_type, A_inner@1}, {reaction_type_custom_emoji_reaction_type, B_inner@1}} ->
            erlang:element(3, A_inner@1) =:= erlang:element(3, B_inner@1);

        {{reaction_type_paid_reaction_type, _}, {reaction_type_paid_reaction_type, _}} ->
            true;

        {_, _} ->
            false
    end.

-spec has_removed_reactions(telega@model@types:message_reaction_updated()) -> boolean().
-doc(~" Check if there are removed reactions (old_reaction has items not in new_reaction)").
has_removed_reactions(Update) ->
    gleam@list:any(erlang:element(7, Update), fun(Old_r) ->
        not gleam@list:any(erlang:element(8, Update), fun(New_r) ->
            reaction_type_equals(Old_r, New_r)
        end)
    end).

-spec has_added_reactions(telega@model@types:message_reaction_updated()) -> boolean().
-doc(~" Check if there are added reactions (new_reaction has items not in old_reaction)").
has_added_reactions(Update) ->
    gleam@list:any(erlang:element(8, Update), fun(New_r) ->
        not gleam@list:any(erlang:element(7, Update), fun(Old_r) ->
            reaction_type_equals(New_r, Old_r)
        end)
    end).

-spec has_paid_reaction(list(telega@model@types:reaction_type())) -> boolean().
-doc(~" Check if any reaction is a paid reaction").
has_paid_reaction(Reactions) ->
    gleam@list:any(Reactions, fun(Reaction) ->
        case Reaction of
            {reaction_type_paid_reaction_type, _} ->
                true;

            _ ->
                false
        end
    end).

-spec matches_reaction_emojis(list(telega@model@types:reaction_type()), list(binary())) -> boolean().
-doc(~" Check if any reaction matches the specified emojis").
matches_reaction_emojis(Reactions, Emojis) ->
    gleam@list:any(Reactions, fun(Reaction) ->
        case Reaction of
            {reaction_type_emoji_reaction_type, Inner} ->
                gleam@list:contains(Emojis, erlang:element(3, Inner));

            _ ->
                false
        end
    end).

-spec matches_pattern(pattern(), binary()) -> boolean().
-doc(~" Check if text matches pattern").
matches_pattern(Pattern, Text) ->
    case Pattern of
        {exact, P} ->
            Text =:= P;

        {prefix, P@1} ->
            gleam_stdlib:string_starts_with(Text, P@1);

        {contains, P@2} ->
            gleam_stdlib:contains_string(Text, P@2);

        {suffix, P@3} ->
            gleam_stdlib:string_ends_with(Text, P@3)
    end.

-spec route_matches(route(any(), any(), any()), telega@update:update()) -> boolean().
-doc(~" Check if a route matches an update").
route_matches(Route, Update) ->
    case {Route, Update} of
        {{text_pattern_route, Pattern, _}, {text_update, _, _, Text, _, _}} ->
            matches_pattern(Pattern, Text);

        {{photo_route, _}, {photo_update, _, _, _, _, _}} ->
            true;

        {{video_route, _}, {video_update, _, _, _, _, _}} ->
            true;

        {{voice_route, _}, {voice_update, _, _, _, _, _}} ->
            true;

        {{audio_route, _}, {audio_update, _, _, _, _, _}} ->
            true;

        {{media_group_route, _}, {media_group_update, _, _, _, _, _}} ->
            true;

        {{web_app_data_route, _}, {web_app_update, _, _, _, _, _}} ->
            true;

        {{edited_message_route, _}, {edited_message_update, _, _, _, _}} ->
            true;

        {{channel_post_route, _}, {channel_post_update, _, _, _, _}} ->
            true;

        {{edited_channel_post_route, _}, {edited_channel_post_update, _, _, _, _}} ->
            true;

        {{business_message_route, _}, {business_message_update, _, _, _, _}} ->
            true;

        {{inline_query_route, _}, {inline_query_update, _, _, _, _}} ->
            true;

        {{chosen_inline_result_route, _}, {chosen_inline_result_update, _, _, _, _}} ->
            true;

        {{shipping_query_route, _}, {shipping_query_update, _, _, _, _}} ->
            true;

        {{pre_checkout_query_route, _}, {pre_checkout_query_update, _, _, _, _}} ->
            true;

        {{paid_media_purchase_route, _}, {paid_media_purchase_update, _, _, _, _}} ->
            true;

        {{poll_route, _}, {poll_update, _, _, _, _}} ->
            true;

        {{poll_answer_route, _}, {poll_answer_update, _, _, _, _}} ->
            true;

        {{message_reaction_route, _}, {message_reaction_update, _, _, _, _}} ->
            true;

        {{message_reaction_emoji_route, Emojis, _}, {message_reaction_update, _, _, Message_reaction_updated, _}} ->
            matches_reaction_emojis(erlang:element(8, Message_reaction_updated), Emojis);

        {{message_reaction_paid_route, _}, {message_reaction_update, _, _, Message_reaction_updated@1, _}} ->
            has_paid_reaction(erlang:element(8, Message_reaction_updated@1));

        {{message_reaction_added_route, _}, {message_reaction_update, _, _, Message_reaction_updated@2, _}} ->
            has_added_reactions(Message_reaction_updated@2);

        {{message_reaction_removed_route, _}, {message_reaction_update, _, _, Message_reaction_updated@3, _}} ->
            has_removed_reactions(Message_reaction_updated@3);

        {{message_reaction_count_route, _}, {message_reaction_count_update, _, _, _, _}} ->
            true;

        {{chat_member_updated_route, _}, {chat_member_update, _, _, _, _}} ->
            true;

        {{my_chat_member_updated_route, _}, {my_chat_member_update, _, _, _, _}} ->
            true;

        {{chat_join_request_route, _}, {chat_join_request_update, _, _, _, _}} ->
            true;

        {{chat_boost_route, _}, {chat_boost_update, _, _, _, _}} ->
            true;

        {{removed_chat_boost_route, _}, {removed_chat_boost, _, _, _, _}} ->
            true;

        {{unknown_update_route, _}, {unknown_update, _, _, _}} ->
            true;

        {{custom_route, Matcher, _}, _} ->
            Matcher(Update);

        {{filtered_route, Filter, _}, _} ->
            evaluate_filter(Filter, Update);

        {_, _} ->
            false
    end.

-spec pattern_specificity(binary()) -> integer().
-doc(~" How specific a callback pattern key is: the length of its payload, so
 `Prefix(\"raid_pick:\")` outranks `Prefix(\"\")`. A key with no recognised tag
 cannot match anything, so its rank never gets consulted.").
pattern_specificity(Key) ->
    case gleam@string:split_once(Key, ~":") of
        {ok, {~"prefix", Payload}} ->
            string:length(Payload);

        {ok, {~"contains", Payload}} ->
            string:length(Payload);

        {ok, {~"suffix", Payload}} ->
            string:length(Payload);

        _ ->
            0
    end.

-spec matches_callback_pattern(binary(), binary()) -> boolean().
-doc(~" Check if a callback pattern key matches the data. The pattern payload
 may itself contain \":\" (e.g. `Prefix(\"travel_to:\")`), so split only on
 the first delimiter. An `exact:` key never matches here — it is resolved
 by the direct lookup in `find_callback_by_data` before patterns are tried.").
matches_callback_pattern(Key, Data) ->
    case gleam@string:split_once(Key, ~":") of
        {ok, {~"prefix", Prefix}} ->
            gleam_stdlib:string_starts_with(Data, Prefix);

        {ok, {~"contains", Substr}} ->
            gleam_stdlib:contains_string(Data, Substr);

        {ok, {~"suffix", Suffix}} ->
            gleam_stdlib:string_ends_with(Data, Suffix);

        _ ->
            false
    end.

-spec find_callback_by_pattern(gleam@dict:dict(binary(), fun((telega@context:context(AMDS, AMDT, AMDU), telega@update:update()) -> {ok, telega@context:context(AMDS, AMDT, AMDU)} | {error, AMDT})), binary()) -> gleam@option:option({binary(), fun((telega@context:context(AMDS, AMDT, AMDU), telega@update:update()) -> {ok, telega@context:context(AMDS, AMDT, AMDU)} | {error, AMDT})}).
-doc(~" Find callback handler by pattern matching. The MOST SPECIFIC matching
 pattern wins, not whichever one the callback map happens to yield first:
 routes live in a `Dict`, and its iteration order is sorted for a small
 Erlang map but hash-derived past 32 keys — so \"first match\" is not a
 property a bot can rely on. Specificity is the length of the pattern's
 payload, which makes the catch-all `Prefix(\"\")` a flow registry installs
 for auto-resume (`flow/registry.apply_to_router`) the LAST resort it is
 meant to be, behind every route the bot registered itself. Equal-length
 patterns are broken by key order so the choice stays deterministic.").
find_callback_by_pattern(Callbacks, Data) ->
    _pipe = maps:to_list(Callbacks),
    _pipe@1 = gleam@list:filter(_pipe, fun(Entry) ->
        {Key, _} = Entry,
        matches_callback_pattern(Key, Data)
    end),
    _pipe@2 = gleam@list:sort(_pipe@1, fun(A, B) ->
        {Key_a, _} = A,
        {Key_b, _} = B,
        case gleam@int:compare(pattern_specificity(Key_b), pattern_specificity(Key_a)) of
            eq ->
                gleam@string:compare(Key_a, Key_b);

            Ordering ->
                Ordering
        end
    end),
    _pipe@3 = gleam@list:first(_pipe@2),
    _pipe@4 = gleam@result:map(_pipe@3, fun(Entry) ->
        {Key, Handler} = Entry,
        {<<"callback:"/utf8, Key/binary>>, Handler}
    end),
    gleam@option:from_result(_pipe@4).

-spec find_callback_by_data(gleam@dict:dict(binary(), fun((telega@context:context(AMDG, AMDH, AMDI), telega@update:update()) -> {ok, telega@context:context(AMDG, AMDH, AMDI)} | {error, AMDH})), binary()) -> gleam@option:option({binary(), fun((telega@context:context(AMDG, AMDH, AMDI), telega@update:update()) -> {ok, telega@context:context(AMDG, AMDH, AMDI)} | {error, AMDH})}).
-doc(~" Find callback handler by data string").
find_callback_by_data(Callbacks, Data) ->
    Key = callback_key({exact, Data}),
    case gleam_stdlib:map_get(Callbacks, Key) of
        {ok, Handler} ->
            {some, {<<"callback:"/utf8, Key/binary>>, Handler}};

        {error, _} ->
            find_callback_by_pattern(Callbacks, Data)
    end.

-spec command_lookup_key(gleam@option:option(binary()), binary()) -> binary().
-doc(~" The key a command update is looked up under.

 `/help@yourbot` in a group addresses this bot, so the `@suffix` is dropped
 when it names us. Both the lookup and `can_handle_update` go through here —
 a second copy is how the two drifted apart.
 The key a received command is looked up by: `@botname` stripped when it
 addresses this bot, then normalized the same way registration normalizes.
 Telegram usernames are case-insensitive too, so the suffix is compared in
 lower case.").
command_lookup_key(Bot_username, Command) ->
    case {Bot_username, gleam@string:split_once(Command, ~"@")} of
        {{some, Username}, {ok, {Command_text, Suffix}}} ->
            case (Username /= ~"") andalso (string:lowercase(Username) =:= string:lowercase(Suffix)) of
                true ->
                    normalize_command(Command_text);

                false ->
                    normalize_command(Command)
            end;

        {_, _} ->
            normalize_command(Command)
    end.

-spec can_handle_update(router(AMBM, AMBN, AMBO), telega@update:update(), telega@context:context(AMBM, AMBN, AMBO)) -> boolean().
-doc(~" Whether a router has anything to say about an update.

 Answered with the very matchers dispatch uses — `route_matches` for routes,
 the command and callback lookups for the two dictionaries — so a branch can
 never claim an update it would then decline to handle, or decline one it
 has a route for.").
can_handle_update(Router, Update, Context) ->
    gleam@bool:guard(not in_scope(Router, Update), false, fun() ->
        Keyed = case Update of
            {command_update, _, _, Cmd, _, _} ->
                gleam@dict:has_key(erlang:element(2, Router), command_lookup_key(erlang:element(6, erlang:element(8, Context)), erlang:element(3, Cmd)));

            {callback_query_update, _, _, Query, _} ->
                case erlang:element(7, Query) of
                    {some, Data} ->
                        gleam@option:is_some(find_callback_by_data(erlang:element(4, Router), Data));

                    none ->
                        false
                end;

            _ ->
                false
        end,
        ((Keyed orelse gleam@list:any(erlang:element(5, Router), fun(_capture) ->
            route_matches(_capture, Update)
        end)) orelse gleam@option:is_some(erlang:element(6, Router))) orelse gleam@option:is_some(first_branch(erlang:element(11, Router), Update, Context))
    end).

-spec first_branch(list(branch(ALZH, ALZI, ALZJ)), telega@update:update(), telega@context:context(ALZH, ALZI, ALZJ)) -> gleam@option:option(router(ALZH, ALZI, ALZJ)).
-doc(~" The first branch that both passes its filter and can handle the update.").
first_branch(Branches, Update, Ctx) ->
    _pipe = gleam@list:find(Branches, fun(B) ->
        Selected = case erlang:element(2, B) of
            {some, F} ->
                matches(F, Update);

            none ->
                true
        end,
        Selected andalso can_handle_update(erlang:element(3, B), Update, Ctx)
    end),
    _pipe@1 = gleam@result:map(_pipe, fun(B) ->
        erlang:element(3, B)
    end),
    gleam@option:from_result(_pipe@1).

-spec find_callback_handler(router(AMCW, AMCX, AMCY), telega@update:update()) -> gleam@option:option({binary(), fun((telega@context:context(AMCW, AMCX, AMCY), telega@update:update()) -> {ok, telega@context:context(AMCW, AMCX, AMCY)} | {error, AMCX})}).
-doc(~" Find a callback handler").
find_callback_handler(Router, Update) ->
    case {Router, Update} of
        {{router, _, _, Callbacks, _, _, _, _, _, _, _}, {callback_query_update, _, _, Query, _}} ->
            case erlang:element(7, Query) of
                {some, Data} ->
                    find_callback_by_data(Callbacks, Data);

                none ->
                    none
            end;

        {_, _} ->
            none
    end.

-spec find_command_handler(router(AMCJ, AMCK, AMCL), telega@update:update(), telega@context:context(AMCJ, AMCK, AMCL)) -> gleam@option:option({binary(), fun((telega@context:context(AMCJ, AMCK, AMCL), telega@update:update()) -> {ok, telega@context:context(AMCJ, AMCK, AMCL)} | {error, AMCK})}).
-doc(~" Find a command handler").
find_command_handler(Router, Update, Context) ->
    case {Router, Update} of
        {{router, Commands, _, _, _, _, _, _, _, _, _}, {command_update, _, _, Command, _, _}} ->
            Key = command_lookup_key(erlang:element(6, erlang:element(8, Context)), erlang:element(3, Command)),
            _pipe = gleam_stdlib:map_get(Commands, Key),
            _pipe@1 = gleam@result:map(_pipe, fun(Handler) ->
                {<<"command:/"/utf8, Key/binary>>, Handler}
            end),
            gleam@option:from_result(_pipe@1);

        {_, _} ->
            none
    end.

-spec handler_for_route(route(AMFI, AMFJ, AMFK), telega@update:update()) -> fun((telega@context:context(AMFI, AMFJ, AMFK), telega@update:update()) -> {ok, telega@context:context(AMFI, AMFJ, AMFK)} | {error, AMFJ}).
handler_for_route(Route, Update) ->
    case {Route, Update} of
        {{text_pattern_route, _, Handler}, {text_update, _, _, Text, _, _}} ->
            fun(Ctx, _) ->
                Handler(Ctx, Text)
            end;

        {{photo_route, Handler@1}, {photo_update, _, _, Photos, _, _}} ->
            fun(Ctx, _) ->
                Handler@1(Ctx, Photos)
            end;

        {{video_route, Handler@2}, {video_update, _, _, Video, _, _}} ->
            fun(Ctx, _) ->
                Handler@2(Ctx, Video)
            end;

        {{voice_route, Handler@3}, {voice_update, _, _, Voice, _, _}} ->
            fun(Ctx, _) ->
                Handler@3(Ctx, Voice)
            end;

        {{audio_route, Handler@4}, {audio_update, _, _, Audio, _, _}} ->
            fun(Ctx, _) ->
                Handler@4(Ctx, Audio)
            end;

        {{media_group_route, Handler@5}, {media_group_update, _, _, Media_group_id, Messages, _}} ->
            fun(Ctx, _) ->
                Handler@5(Ctx, Media_group_id, Messages)
            end;

        {{web_app_data_route, Handler@6}, {web_app_update, _, _, Web_app_data, _, _}} ->
            fun(Ctx, _) ->
                Handler@6(Ctx, Web_app_data)
            end;

        {{edited_message_route, Handler@7}, {edited_message_update, _, _, Message, _}} ->
            fun(Ctx, _) ->
                Handler@7(Ctx, Message)
            end;

        {{channel_post_route, Handler@8}, {channel_post_update, _, _, Post, _}} ->
            fun(Ctx, _) ->
                Handler@8(Ctx, Post)
            end;

        {{edited_channel_post_route, Handler@9}, {edited_channel_post_update, _, _, Post@1, _}} ->
            fun(Ctx, _) ->
                Handler@9(Ctx, Post@1)
            end;

        {{business_message_route, Handler@10}, {business_message_update, _, _, Message@1, _}} ->
            fun(Ctx, _) ->
                Handler@10(Ctx, Message@1)
            end;

        {{inline_query_route, Handler@11}, {inline_query_update, _, _, Inline_query, _}} ->
            fun(Ctx, _) ->
                Handler@11(Ctx, Inline_query)
            end;

        {{chosen_inline_result_route, Handler@12}, {chosen_inline_result_update, _, _, Chosen_inline_result, _}} ->
            fun(Ctx, _) ->
                Handler@12(Ctx, Chosen_inline_result)
            end;

        {{shipping_query_route, Handler@13}, {shipping_query_update, _, _, Shipping_query, _}} ->
            fun(Ctx, _) ->
                Handler@13(Ctx, Shipping_query)
            end;

        {{pre_checkout_query_route, Handler@14}, {pre_checkout_query_update, _, _, Pre_checkout_query, _}} ->
            fun(Ctx, _) ->
                Handler@14(Ctx, Pre_checkout_query)
            end;

        {{paid_media_purchase_route, Handler@15}, {paid_media_purchase_update, _, _, Paid_media_purchased, _}} ->
            fun(Ctx, _) ->
                Handler@15(Ctx, Paid_media_purchased)
            end;

        {{poll_route, Handler@16}, {poll_update, _, _, Poll, _}} ->
            fun(Ctx, _) ->
                Handler@16(Ctx, Poll)
            end;

        {{poll_answer_route, Handler@17}, {poll_answer_update, _, _, Poll_answer, _}} ->
            fun(Ctx, _) ->
                Handler@17(Ctx, Poll_answer)
            end;

        {{message_reaction_route, Handler@18}, {message_reaction_update, _, _, Message_reaction_updated, _}} ->
            fun(Ctx, _) ->
                Handler@18(Ctx, Message_reaction_updated)
            end;

        {{message_reaction_emoji_route, _, Handler@19}, {message_reaction_update, _, _, Message_reaction_updated@1, _}} ->
            fun(Ctx, _) ->
                Handler@19(Ctx, Message_reaction_updated@1)
            end;

        {{message_reaction_paid_route, Handler@20}, {message_reaction_update, _, _, Message_reaction_updated@2, _}} ->
            fun(Ctx, _) ->
                Handler@20(Ctx, Message_reaction_updated@2)
            end;

        {{message_reaction_added_route, Handler@21}, {message_reaction_update, _, _, Message_reaction_updated@3, _}} ->
            fun(Ctx, _) ->
                Handler@21(Ctx, Message_reaction_updated@3)
            end;

        {{message_reaction_removed_route, Handler@22}, {message_reaction_update, _, _, Message_reaction_updated@4, _}} ->
            fun(Ctx, _) ->
                Handler@22(Ctx, Message_reaction_updated@4)
            end;

        {{message_reaction_count_route, Handler@23}, {message_reaction_count_update, _, _, Message_reaction_count_updated, _}} ->
            fun(Ctx, _) ->
                Handler@23(Ctx, Message_reaction_count_updated)
            end;

        {{chat_member_updated_route, Handler@24}, {chat_member_update, _, _, Chat_member_updated, _}} ->
            fun(Ctx, _) ->
                Handler@24(Ctx, Chat_member_updated)
            end;

        {{my_chat_member_updated_route, Handler@25}, {my_chat_member_update, _, _, Chat_member_updated@1, _}} ->
            fun(Ctx, _) ->
                Handler@25(Ctx, Chat_member_updated@1)
            end;

        {{chat_join_request_route, Handler@26}, {chat_join_request_update, _, _, Chat_join_request, _}} ->
            fun(Ctx, _) ->
                Handler@26(Ctx, Chat_join_request)
            end;

        {{chat_boost_route, Handler@27}, {chat_boost_update, _, _, Chat_boost, _}} ->
            fun(Ctx, _) ->
                Handler@27(Ctx, Chat_boost)
            end;

        {{removed_chat_boost_route, Handler@28}, {removed_chat_boost, _, _, Removed_chat_boost, _}} ->
            fun(Ctx, _) ->
                Handler@28(Ctx, Removed_chat_boost)
            end;

        {{unknown_update_route, Handler@29}, _} ->
            Handler@29;

        {{custom_route, _, Handler@30}, _} ->
            Handler@30;

        {{filtered_route, _, Handler@31}, _} ->
            Handler@31;

        {_, _} ->
            fun(Ctx, _) ->
                {ok, Ctx}
            end
    end.

-spec route_label(route(any(), any(), any())) -> binary().
-doc(~" A stable, low-cardinality name for a route — what `telega.update.stop`
 reports as `route` and what [`matched_route`](#matched_route) returns.

 Names come from the route's own registration (a text pattern's payload, a
 reaction route's emojis), never from the update, so the set of values a
 running bot can emit is bounded by the routes it registered.").
route_label(Route) ->
    case Route of
        {text_pattern_route, Pattern, _} ->
            <<"text:"/utf8, (callback_key(Pattern))/binary>>;

        {photo_route, _} ->
            ~"photo";

        {video_route, _} ->
            ~"video";

        {voice_route, _} ->
            ~"voice";

        {audio_route, _} ->
            ~"audio";

        {media_group_route, _} ->
            ~"media_group";

        {web_app_data_route, _} ->
            ~"web_app_data";

        {edited_message_route, _} ->
            ~"edited_message";

        {channel_post_route, _} ->
            ~"channel_post";

        {edited_channel_post_route, _} ->
            ~"edited_channel_post";

        {business_message_route, _} ->
            ~"business_message";

        {inline_query_route, _} ->
            ~"inline_query";

        {chosen_inline_result_route, _} ->
            ~"chosen_inline_result";

        {shipping_query_route, _} ->
            ~"shipping_query";

        {pre_checkout_query_route, _} ->
            ~"pre_checkout_query";

        {paid_media_purchase_route, _} ->
            ~"paid_media_purchase";

        {poll_route, _} ->
            ~"poll";

        {poll_answer_route, _} ->
            ~"poll_answer";

        {message_reaction_route, _} ->
            ~"message_reaction";

        {message_reaction_emoji_route, Emojis, _} ->
            <<"message_reaction:emoji:"/utf8, (gleam@string:join(Emojis, ~","))/binary>>;

        {message_reaction_paid_route, _} ->
            ~"message_reaction:paid";

        {message_reaction_added_route, _} ->
            ~"message_reaction:added";

        {message_reaction_removed_route, _} ->
            ~"message_reaction:removed";

        {message_reaction_count_route, _} ->
            ~"message_reaction_count";

        {chat_member_updated_route, _} ->
            ~"chat_member";

        {my_chat_member_updated_route, _} ->
            ~"my_chat_member";

        {chat_join_request_route, _} ->
            ~"chat_join_request";

        {chat_boost_route, _} ->
            ~"chat_boost";

        {removed_chat_boost_route, _} ->
            ~"removed_chat_boost";

        {unknown_update_route, _} ->
            ~"unknown_update";

        {custom_route, _, _} ->
            ~"custom";

        {filtered_route, _, _} ->
            ~"filtered"
    end.

-spec text_pattern_specificity(pattern()) -> integer().
-doc(~" How specific a text pattern is — the same rule `pattern_specificity` applies
 to encoded callback keys: the length of the payload it constrains, with an
 exact match stricter than a prefix of equal length. `Prefix(\"\")` scores 0,
 which is what makes it a last resort.").
text_pattern_specificity(Pattern) ->
    case Pattern of
        {exact, Value} ->
            string:length(Value) + 1;

        {prefix, Value@1} ->
            string:length(Value@1);

        {contains, Value@1} ->
            string:length(Value@1);

        {suffix, Value@1} ->
            string:length(Value@1)
    end.

-spec pick_route(route(AMEV, AMEW, AMEX), list(route(AMEV, AMEW, AMEX))) -> route(AMEV, AMEW, AMEX).
-doc(~" Which of the matching routes actually runs. Routes are PREPENDED, so the
 list runs newest-first and the first match wins — with one exception: among
 matching text PATTERNS the most specific one wins, so the `on_any_text`
 catch-all a flow registry installs for auto-resume
 (`flow/registry.apply_to_router`) cannot shadow the `on_text` routes a bot
 registered before it. Every other route kind keeps its position, so a
 filtered or custom route still outranks a text pattern the way it always
 did.").
pick_route(First, Rest) ->
    case First of
        {text_pattern_route, _, _} ->
            gleam@list:fold(Rest, First, fun(Best, Candidate) ->
                case {Best, Candidate} of
                    {{text_pattern_route, Chosen, _}, {text_pattern_route, Offered, _}} ->
                        case text_pattern_specificity(Offered) > text_pattern_specificity(Chosen) of
                            true ->
                                Candidate;

                            false ->
                                Best
                        end;

                    {_, _} ->
                        Best
                end
            end);

        _ ->
            First
    end.

-spec find_matching_route(list(route(AMEE, AMEF, AMEG)), telega@update:update()) -> gleam@option:option({binary(), fun((telega@context:context(AMEE, AMEF, AMEG), telega@update:update()) -> {ok, telega@context:context(AMEE, AMEF, AMEG)} | {error, AMEF})}).
-doc(~" Try routes, then fallback
 Find matching route for an update").
find_matching_route(Routes, Update) ->
    case gleam@list:filter(Routes, fun(_capture) ->
        route_matches(_capture, Update)
    end) of
        [] ->
            none;

        [First | Rest] ->
            Route = pick_route(First, Rest),
            {some, {route_label(Route), handler_for_route(Route, Update)}}
    end.

-spec own_handler(router(AMBV, AMBW, AMBX), telega@update:update(), telega@context:context(AMBV, AMBW, AMBX)) -> gleam@option:option({binary(), fun((telega@context:context(AMBV, AMBW, AMBX), telega@update:update()) -> {ok, telega@context:context(AMBV, AMBW, AMBX)} | {error, AMBW})}).
-doc(~" Find the appropriate handler for an update
 The handler for an update, together with the label of the route it came
 from. The label is what `telega.update.stop` reports as `route`.").
own_handler(Router, Update, Context) ->
    From_routes = fun() ->
        find_matching_route(erlang:element(5, Router), Update)
    end,
    case Update of
        {command_update, _, _, _, _, _} ->
            _pipe = find_command_handler(Router, Update, Context),
            gleam@option:lazy_or(_pipe, From_routes);

        {callback_query_update, _, _, _, _} ->
            _pipe@1 = find_callback_handler(Router, Update),
            gleam@option:lazy_or(_pipe@1, From_routes);

        _ ->
            From_routes()
    end.

-spec apply_middleware(fun((telega@context:context(AMGA, AMGB, AMGC), telega@update:update()) -> {ok, telega@context:context(AMGA, AMGB, AMGC)} | {error, AMGB}), list(fun((fun((telega@context:context(AMGA, AMGB, AMGC), telega@update:update()) -> {ok, telega@context:context(AMGA, AMGB, AMGC)} | {error, AMGB})) -> fun((telega@context:context(AMGA, AMGB, AMGC), telega@update:update()) -> {ok, telega@context:context(AMGA, AMGB, AMGC)} | {error, AMGB})))) -> fun((telega@context:context(AMGA, AMGB, AMGC), telega@update:update()) -> {ok, telega@context:context(AMGA, AMGB, AMGC)} | {error, AMGB}).
-doc(~" Apply middleware to a handler").
apply_middleware(Handler, Middleware) ->
    gleam@list:fold(Middleware, Handler, fun(H, Mw) ->
        Mw(H)
    end).

-spec dispatch(router(ALYV, ALYW, ALYX), telega@update:update(), telega@context:context(ALYV, ALYW, ALYX)) -> fun((telega@context:context(ALYV, ALYW, ALYX), telega@update:update()) -> {ok, telega@context:context(ALYV, ALYW, ALYX)} | {error, ALYW}).
-doc(~" What handles the update: one of this router's own routes, the first branch
 whose filter passes and which has a route for it, or the fallback. Records
 the match for `matched_route` on the way; a branch records its own.").
dispatch(Router, Update, Ctx) ->
    case own_handler(Router, Update, Ctx) of
        {some, {Route, Handler}} ->
            record_match(Ctx, erlang:element(10, Router), Route),
            Handler;

        none ->
            case first_branch(erlang:element(11, Router), Update, Ctx) of
                {some, Leaf} ->
                    fun(Ctx@1, Upd) ->
                        handle(Leaf, Ctx@1, Upd)
                    end;

                none ->
                    case erlang:element(6, Router) of
                        {some, Handler@1} ->
                            record_match(Ctx, erlang:element(10, Router), ~"fallback"),
                            Handler@1;

                        none ->
                            record_match(Ctx, erlang:element(10, Router), ~"unmatched"),
                            fun(Ctx@1, _) ->
                                {ok, Ctx@1}
                            end
                    end
            end
    end.

-spec handle(router(ALVQ, ALVR, ALVS), telega@context:context(ALVQ, ALVR, ALVS), telega@update:update()) -> {ok, telega@context:context(ALVQ, ALVR, ALVS)} | {error, ALVR}.
-doc(~" Process an update: this router's own route if one matches, else the first
 branch whose filter passes and which has a route for it, else the fallback.
 Middleware and the catch handler wrap whichever of those ran.").
handle(Router, Ctx, Update) ->
    gleam@bool:guard(not in_scope(Router, Update), {ok, Ctx}, fun() ->
        Handler = apply_middleware(dispatch(Router, Update, Ctx), erlang:element(7, Router)),
        case erlang:element(8, Router) of
            {some, Catch_fn} ->
                case Handler(Ctx, Update) of
                    {ok, Result} ->
                        {ok, Result};

                    {error, Err} ->
                        Catch_fn(Err)
                end;

            none ->
                Handler(Ctx, Update)
        end
    end).

-spec merge_scopes(gleam@option:option(fun((telega@update:update()) -> boolean())), gleam@option:option(fun((telega@update:update()) -> boolean()))) -> gleam@option:option(fun((telega@update:update()) -> boolean())).
-doc(~" A merged router is in scope when either side is; unscoped stays unscoped.").
merge_scopes(First, Second) ->
    case {First, Second} of
        {none, Other} ->
            Other;

        {Other, none} ->
            Other;

        {{some, First@1}, {some, Second@1}} ->
            {some, fun(U) ->
                First@1(U) orelse Second@1(U)
            end}
    end.

-spec merge_keeping_first(gleam@dict:dict(ALWQ, ALWR), gleam@dict:dict(ALWQ, ALWR)) -> gleam@dict:dict(ALWQ, ALWR).
-doc(~" Merge `incoming` into `base`, keeping `base`'s value on key conflicts.").
merge_keeping_first(Incoming, Base) ->
    gleam@dict:fold(Incoming, Base, fun(Acc, Key, Value) ->
        case gleam@dict:has_key(Acc, Key) of
            true ->
                Acc;

            false ->
                gleam@dict:insert(Acc, Key, Value)
        end
    end).

-spec merge(router(ALWE, ALWF, ALWG), router(ALWE, ALWF, ALWG)) -> router(ALWE, ALWF, ALWG).
-doc(~" Merge two routers into one flat router. All routes are combined, with the
 first router's routes taking priority in case of conflicts. Middleware and
 catch handlers are shared; branches are kept in order, first's before
 second's.").
merge(First, Second) ->
    {router, merge_keeping_first(erlang:element(2, Second), erlang:element(2, First)), merge_keeping_first(erlang:element(3, Second), erlang:element(3, First)), merge_keeping_first(erlang:element(4, Second), erlang:element(4, First)), lists:append(erlang:element(5, First), erlang:element(5, Second)), gleam@option:'or'(erlang:element(6, First), erlang:element(6, Second)), lists:append(erlang:element(7, First), erlang:element(7, Second)), gleam@option:'or'(erlang:element(8, First), erlang:element(8, Second)), merge_scopes(erlang:element(9, First), erlang:element(9, Second)), <<<<(erlang:element(10, First))/binary, "+"/utf8>>/binary, (erlang:element(10, Second))/binary>>, lists:append(erlang:element(11, First), erlang:element(11, Second))}.

-spec append(router(ALXB, ALXC, ALXD), router(ALXB, ALXC, ALXD)) -> router(ALXB, ALXC, ALXD).
-doc(~" Add a router that is consulted for every update this router's own routes
 decline, after the branches already added.").
append(Router, Leaf) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), lists:append(erlang:element(11, Router), [{branch, none, Leaf}])}.

-spec branch(router(ALXN, ALXO, ALXP), filter(), router(ALXN, ALXO, ALXP)) -> router(ALXN, ALXO, ALXP).
-doc(~" Add a router that is only consulted when `when` matches the update.

 ```gleam
 router.new(\"app\")
 |> router.branch(router.is_private_chat(), private_router)
 |> router.branch(router.is_group_chat(), group_router)
 ```").
branch(Router, Filter, Leaf) ->
    {router, erlang:element(2, Router), erlang:element(3, Router), erlang:element(4, Router), erlang:element(5, Router), erlang:element(6, Router), erlang:element(7, Router), erlang:element(8, Router), erlang:element(9, Router), erlang:element(10, Router), lists:append(erlang:element(11, Router), [{branch, {some, Filter}, Leaf}])}.

-spec compose(router(ALXZ, ALYA, ALYB), router(ALXZ, ALYA, ALYB)) -> router(ALXZ, ALYA, ALYB).
-doc(~" Compose two routers: both are tried in order. The result is named
 `first+second`.").
compose(First, Second) ->
    _pipe = new(<<<<(erlang:element(10, First))/binary, "+"/utf8>>/binary, (erlang:element(10, Second))/binary>>),
    _pipe@1 = append(_pipe, First),
    append(_pipe@1, Second).

-spec compose_many(list(router(ALYL, ALYM, ALYN))) -> router(ALYL, ALYM, ALYN).
-doc(~" Compose many routers, tried in order.").
compose_many(Routers) ->
    case Routers of
        [] ->
            new(~"empty");

        _ ->
            _pipe = Routers,
            _pipe@1 = gleam@list:map(_pipe, fun(R) ->
                erlang:element(10, R)
            end),
            _pipe@2 = gleam@string:join(_pipe@1, ~"+"),
            _pipe@3 = new(_pipe@2),
            fun(_capture) ->
                gleam@list:fold(Routers, _capture, fun append/2)
            end(_pipe@3)
    end.

-spec registered_commands(router(any(), any(), any())) -> list({binary(), binary()}).
-doc(~" List every command registered with a description, as `#(command, description)`
 pairs sorted by command name — this router's own and its branches', an
 earlier registration winning a duplicate. Commands added with `on_command`
 (no description) are omitted.

 This is what `telega.with_auto_commands` feeds into `setMyCommands`.").
registered_commands(Router) ->
    _pipe = erlang:element(11, Router),
    _pipe@1 = gleam@list:fold(_pipe, erlang:element(3, Router), fun(Acc, B) ->
        merge_keeping_first(maps:from_list(registered_commands(erlang:element(3, B))), Acc)
    end),
    _pipe@2 = maps:to_list(_pipe@1),
    gleam@list:sort(_pipe@2, fun(A, B) ->
        gleam@string:compare(erlang:element(1, A), erlang:element(1, B))
    end).

-spec route_update_type(route(any(), any(), any())) -> {ok, binary()} | {error, nil}.
-doc(~" Map a concrete route to the Telegram `allowed_updates` string it consumes.
 Wildcard routes have no such string and are filtered out before this runs.").
route_update_type(Route) ->
    case Route of
        {text_pattern_route, _, _} ->
            {ok, ~"message"};

        {photo_route, _} ->
            {ok, ~"message"};

        {video_route, _} ->
            {ok, ~"message"};

        {voice_route, _} ->
            {ok, ~"message"};

        {audio_route, _} ->
            {ok, ~"message"};

        {media_group_route, _} ->
            {ok, ~"message"};

        {web_app_data_route, _} ->
            {ok, ~"message"};

        {edited_message_route, _} ->
            {ok, ~"edited_message"};

        {channel_post_route, _} ->
            {ok, ~"channel_post"};

        {edited_channel_post_route, _} ->
            {ok, ~"edited_channel_post"};

        {business_message_route, _} ->
            {ok, ~"business_message"};

        {inline_query_route, _} ->
            {ok, ~"inline_query"};

        {chosen_inline_result_route, _} ->
            {ok, ~"chosen_inline_result"};

        {shipping_query_route, _} ->
            {ok, ~"shipping_query"};

        {pre_checkout_query_route, _} ->
            {ok, ~"pre_checkout_query"};

        {paid_media_purchase_route, _} ->
            {ok, ~"purchased_paid_media"};

        {poll_route, _} ->
            {ok, ~"poll"};

        {poll_answer_route, _} ->
            {ok, ~"poll_answer"};

        {message_reaction_route, _} ->
            {ok, ~"message_reaction"};

        {message_reaction_emoji_route, _, _} ->
            {ok, ~"message_reaction"};

        {message_reaction_paid_route, _} ->
            {ok, ~"message_reaction"};

        {message_reaction_added_route, _} ->
            {ok, ~"message_reaction"};

        {message_reaction_removed_route, _} ->
            {ok, ~"message_reaction"};

        {message_reaction_count_route, _} ->
            {ok, ~"message_reaction_count"};

        {chat_member_updated_route, _} ->
            {ok, ~"chat_member"};

        {my_chat_member_updated_route, _} ->
            {ok, ~"my_chat_member"};

        {chat_join_request_route, _} ->
            {ok, ~"chat_join_request"};

        {chat_boost_route, _} ->
            {ok, ~"chat_boost"};

        {removed_chat_boost_route, _} ->
            {ok, ~"removed_chat_boost"};

        {custom_route, _, _} ->
            {error, nil};

        {filtered_route, _, _} ->
            {error, nil};

        {unknown_update_route, _} ->
            {error, nil}
    end.

-spec is_wildcard_route(route(any(), any(), any())) -> boolean().
-doc(~" A route that can match update kinds no static analysis can enumerate.").
is_wildcard_route(Route) ->
    case Route of
        {custom_route, _, _} ->
            true;

        {filtered_route, _, _} ->
            true;

        {unknown_update_route, _} ->
            true;

        _ ->
            false
    end.

-spec narrowing_gives_up(router(any(), any(), any())) -> boolean().
-doc(~" Whether this router — or any branch — can match update kinds no static
 analysis can enumerate, and so cannot be narrowed at all.").
narrowing_gives_up(Router) ->
    (gleam@option:is_some(erlang:element(6, Router)) orelse gleam@list:any(erlang:element(5, Router), fun is_wildcard_route/1)) orelse gleam@list:any(erlang:element(11, Router), fun(B) ->
        narrowing_gives_up(erlang:element(3, B))
    end).

-spec allowed_updates(router(any(), any(), any())) -> list(binary()).
-doc(~" Derive the set of Telegram update types this router actually handles, as the
 strings expected by `allowed_updates` (e.g. `\"message\"`, `\"callback_query\"`),
 its branches included. The result is deduplicated and sorted for stable
 output.

 If the router — or any branch — has a fallback, custom, filtered, or
 `on_unknown_update` route, the handled set cannot be determined statically
 (those routes can match anything), so an empty list is returned to signal
 \"do not restrict\" — Telegram then sends its default update set. Use a manual
 override when you need narrowing alongside catch-all routes.

 A non-empty result always contains `\"callback_query\"`, even for a router
 with no callback route. Static derivation only sees the router: a handler
 that parks on `bot.wait_callback` is invisible to it, and narrowing the set
 without `callback_query` would leave that conversation waiting forever.
 Allowing it costs nothing when unused — Telegram only sends callback queries
 for keyboards the bot itself put on screen.").
allowed_updates(Router) ->
    gleam@bool:guard(narrowing_gives_up(Router), [], fun() ->
        From_commands = case gleam@dict:is_empty(erlang:element(2, Router)) of
            true ->
                [];

            false ->
                [~"message"]
        end,
        From_callbacks = case gleam@dict:is_empty(erlang:element(4, Router)) of
            true ->
                [];

            false ->
                [~"callback_query"]
        end,
        From_routes = gleam@list:filter_map(erlang:element(5, Router), fun route_update_type/1),
        From_branches = gleam@list:flat_map(erlang:element(11, Router), fun(B) ->
            allowed_updates(erlang:element(3, B))
        end),
        case lists:append([From_commands, From_callbacks, From_routes, From_branches]) of
            [] ->
                [];

            Types ->
                _pipe = [~"callback_query" | Types],
                _pipe@1 = gleam@list:unique(_pipe),
                gleam@list:sort(_pipe@1, fun gleam@string:compare/2)
        end
    end).

-spec routable(router(ALZV, ALZW, ALZX)) -> routable(ALZV, ALZW, ALZX).
-doc(~" Reduce a router to what the bot needs from it.").
routable(Router) ->
    {routable, erlang:element(10, Router), fun(Ctx, Upd) ->
        handle(Router, Ctx, Upd)
    end, allowed_updates(Router), registered_commands(Router)}.

-spec with_logging(fun((telega@context:context(AMGN, AMGO, AMGP), telega@update:update()) -> {ok, telega@context:context(AMGN, AMGO, AMGP)} | {error, AMGO})) -> fun((telega@context:context(AMGN, AMGO, AMGP), telega@update:update()) -> {ok, telega@context:context(AMGN, AMGO, AMGP)} | {error, AMGO}).
-doc(~" Logging middleware - logs update processing").
with_logging(Handler) ->
    fun(Ctx, Update_param) ->
        Update_type = telega@update:to_string(Update_param),
        telega@internal@log:info(<<"Processing "/utf8, Update_type/binary>>),
        case Handler(Ctx, Update_param) of
            {ok, Result} ->
                telega@internal@log:info(<<"Processed "/utf8, Update_type/binary>>),
                {ok, Result};

            {error, Err} ->
                telega@internal@log:error(<<<<<<"Failed to process "/utf8, Update_type/binary>>/binary, ": "/utf8>>/binary, (gleam@string:inspect(Err))/binary>>),
                {error, Err}
        end
    end.

-spec with_filter(fun((telega@update:update()) -> boolean()), fun((telega@context:context(AMGW, AMGX, AMGY), telega@update:update()) -> {ok, telega@context:context(AMGW, AMGX, AMGY)} | {error, AMGX})) -> fun((telega@context:context(AMGW, AMGX, AMGY), telega@update:update()) -> {ok, telega@context:context(AMGW, AMGX, AMGY)} | {error, AMGX}).
-doc(~" Filter middleware - only process updates that match predicate").
with_filter(Predicate, Handler) ->
    fun(Ctx, Update) ->
        case Predicate(Update) of
            true ->
                Handler(Ctx, Update);

            false ->
                {ok, Ctx}
        end
    end.

-spec with_recovery(fun((AMHF) -> {ok, telega@context:context(AMHG, AMHF, AMHH)} | {error, AMHF}), fun((telega@context:context(AMHG, AMHF, AMHH), telega@update:update()) -> {ok, telega@context:context(AMHG, AMHF, AMHH)} | {error, AMHF})) -> fun((telega@context:context(AMHG, AMHF, AMHH), telega@update:update()) -> {ok, telega@context:context(AMHG, AMHF, AMHH)} | {error, AMHF}).
-doc(~" Error recovery middleware").
with_recovery(Recover, Handler) ->
    fun(Ctx, Update) ->
        case Handler(Ctx, Update) of
            {ok, Result} ->
                {ok, Result};

            {error, Err} ->
                Recover(Err)
        end
    end.

-spec with_rate_limit(integer(), integer(), fun((telega@context:context(AMHT, AMHU, AMHV)) -> {ok, telega@context:context(AMHT, AMHU, AMHV)} | {error, AMHU})) -> fun((fun((telega@context:context(AMHT, AMHU, AMHV), telega@update:update()) -> {ok, telega@context:context(AMHT, AMHU, AMHV)} | {error, AMHU})) -> fun((telega@context:context(AMHT, AMHU, AMHV), telega@update:update()) -> {ok, telega@context:context(AMHT, AMHU, AMHV)} | {error, AMHU})).
-doc(~" Per-user flood control middleware: allows at most `limit` updates per
 `window_ms` window for each `{chat_id}:{from_id}` pair. Counters live in
 ETS, so the limit is shared across all routes of the bot.

 `on_limit` is called instead of the handler when the limit is exceeded —
 pass `fn(ctx) { Ok(ctx) }` to drop the update silently, or reply from it
 to inform the user. Every rejected update emits a
 `telega.rate_limit.hit` telemetry event.

 Updates without user context (e.g. poll updates, `from_id` is `-1`) are
 not limited.

 ```gleam
 router.new(\"bot\")
 |> router.use_middleware(router.with_rate_limit(
   limit: 5,
   window_ms: 3000,
   on_limit: fn(ctx) { Ok(ctx) },
 ))
 ```

 Call `with_rate_limit` once at bot setup: the limiter's ETS table is owned
 by the calling process and is deleted when that process exits.").
with_rate_limit(Limit, Window_ms, On_limit) ->
    Limiter = telega@internal@rate_limiter:new(Limit, Window_ms),
    fun(Handler) ->
        fun(Ctx, Update_param) ->
            gleam@bool:lazy_guard(erlang:element(2, Update_param) < 0, fun() ->
                Handler(Ctx, Update_param)
            end, fun() ->
                Key = <<<<(erlang:integer_to_binary(erlang:element(3, Update_param)))/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(erlang:element(2, Update_param)))/binary>>,
                case telega@internal@rate_limiter:hit(Limiter, Key) of
                    true ->
                        Handler(Ctx, Update_param);

                    false ->
                        telega@telemetry:execute([~"telega", ~"rate_limit", ~"hit"], [{~"count", 1}], [{~"chat_id", {int_value, erlang:element(3, Update_param)}}, {~"from_id", {int_value, erlang:element(2, Update_param)}}, {~"update_type", {string_value, telega@update:to_string(Update_param)}}]),
                        On_limit(Ctx)
                end
            end)
        end
    end.

-spec with_timeout(integer(), fun((telega@context:context(AMIH, AMII, AMIJ)) -> {ok, telega@context:context(AMIH, AMII, AMIJ)} | {error, AMII})) -> fun((fun((telega@context:context(AMIH, AMII, AMIJ), telega@update:update()) -> {ok, telega@context:context(AMIH, AMII, AMIJ)} | {error, AMII})) -> fun((telega@context:context(AMIH, AMII, AMIJ), telega@update:update()) -> {ok, telega@context:context(AMIH, AMII, AMIJ)} | {error, AMII})).
-doc(~" Bound how long a handler may run: `ms` milliseconds, after which it is
 killed and `on_timeout` answers the update instead.

 A handler that hangs — an HTTP call without a timeout of its own, a lock
 never released — holds its chat instance, and with it every later update
 of that chat and one `in_flight` slot of the bot, for good. With a
 deadline the chat goes on.

 The handler runs in a process of its own, linked to the chat instance so
 a crash is still a crash. The update's scope travels with it both ways:
 a pre-handler's annotations are readable inside, and a toast the handler
 showed is still known to `reply.answer_callback_once` afterwards. A
 `wait_*` returns at once and parks its continuation, which later runs
 outside this deadline. Every timeout logs, and emits
 `telega.handler.timeout`.

 ```gleam
 router.new(\"bot\")
 |> router.use_middleware(router.with_timeout(
   ms: 30_000,
   on_timeout: fn(ctx) { reply.text(ctx, \"That took too long — try again.\") },
 ))
 ```").
with_timeout(Ms, On_timeout) ->
    fun(Handler) ->
        fun(Ctx, Update_param) ->
            Entries = telega_process_ffi:scope_entries(),
            Reply = gleam@erlang@process:new_subject(),
            Worker = proc_lib:spawn_link(fun() ->
                telega_process_ffi:restore_scope_entries(Entries),
                Result = Handler(Ctx, Update_param),
                gleam@erlang@process:send(Reply, {Result, telega_process_ffi:scope_entries()})
            end),
            case gleam@erlang@process:'receive'(Reply, Ms) of
                {ok, {Result, Entries@1}} ->
                    telega_process_ffi:restore_scope_entries(Entries@1),
                    Result;

                {error, nil} ->
                    gleam@erlang@process:unlink(Worker),
                    gleam@erlang@process:kill(Worker),
                    telega@internal@log:error(<<<<<<<<"Handler for "/utf8, (telega@update:to_string(Update_param))/binary>>/binary, " did not finish within "/utf8>>/binary, (erlang:integer_to_binary(Ms))/binary>>/binary, "ms and was killed"/utf8>>),
                    telega@telemetry:execute([~"telega", ~"handler", ~"timeout"], [{~"timeout", Ms}], [{~"chat_id", {int_value, erlang:element(3, Update_param)}}, {~"from_id", {int_value, erlang:element(2, Update_param)}}, {~"update_type", {string_value, telega@update:to_string(Update_param)}}]),
                    On_timeout(Ctx)
            end
        end
    end.

