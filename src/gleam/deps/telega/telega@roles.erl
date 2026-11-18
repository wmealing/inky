-module(telega@roles).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new_cache/1, is_admin/4, is_owner/4, ensure_admin/4, ensure_owner/4, require_admin/2, require_owner/2]).
-export_type([role_cache/0]).
-moduledoc(~" Role-based access control: gate handlers on a user's chat role.

 Telegram exposes a user's role in a chat through `getChatMember`. This
 module wraps that call with a small TTL cache (one API round-trip is too
 slow to repeat on every message) and exposes it three ways:

 - **Booleans** — [`is_admin`](#is_admin) / [`is_owner`](#is_owner) for ad-hoc
   checks inside a handler.
 - **`use` guards** — [`ensure_admin`](#ensure_admin) / [`ensure_owner`](#ensure_owner)
   wrap a handler body and run an `on_denied` branch otherwise.
 - **Router middleware** — [`require_admin`](#require_admin) /
   [`require_owner`](#require_owner) gate every route of a (sub-)router.

 \"Admin\" means administrator *or* owner; \"owner\" means the chat creator only.

 ## Caching

 [`new_cache`](#new_cache) returns a cache backed by an ETS table owned by the
 calling process — create it once at bot setup, not inside a handler. Entries
 expire after `ttl_ms`; pass `ttl_ms: 0` to disable caching and always hit the
 API. The cache is keyed by `{chat_id}:{user_id}`, so a role change (promote /
 demote) is picked up after at most `ttl_ms`.

 ```gleam
 import telega/roles
 import telega/router

 // Cache roles for 60s.
 let cache = roles.new_cache(ttl_ms: 60_000)

 // Admin-only /ban command:
 router.new(\"admin\")
 |> router.on_command(\"ban\", fn(ctx, _cmd) {
   use ctx <- roles.ensure_admin(ctx, cache, on_denied: fn(ctx) {
     reply.with_text(ctx, \"Admins only.\")
   })
   // ... ban logic, only reached for admins ...
   Ok(ctx)
 })
 ```

 On an API error the check fails closed (access denied) and the result is not
 cached, so the next update retries.").

-opaque role_cache() :: {role_cache, telega@internal@ets_table:ets_table(), integer()}.

-spec new_cache(integer()) -> role_cache().
-doc(~" Create a role cache. Entries expire after `ttl_ms` milliseconds; `ttl_ms: 0`
 disables caching (every check hits the API).

 The cache is process-independent: its ETS table is held by a dedicated
 owner for the lifetime of the VM, so creating it from a short-lived setup
 process is safe — the table used to die with whoever called this, leaving
 every later lookup raising `badarg` inside a chat instance.
").
new_cache(Ttl_ms) ->
    {role_cache, telega@internal@ets_table:create_owned(), Ttl_ms}.

-spec sweep_if_crowded(role_cache()) -> nil.
sweep_if_crowded(Cache) ->
    case telega_ets_ffi:size(erlang:element(2, Cache)) > 10000 of
        false ->
            nil;

        true ->
            Now = telega@internal@utils:current_time_ms(),
            _pipe = ets:tab2list(erlang:element(2, Cache)),
            gleam@list:each(_pipe, fun(Entry) ->
                {Key, _, Expires_at} = Entry,
                case Now >= Expires_at of
                    true ->
                        ets:delete(erlang:element(2, Cache), Key),
                        nil;

                    false ->
                        nil
                end
            end)
    end.

-spec cache_put(role_cache(), binary(), binary()) -> nil.
cache_put(Cache, Key, Status) ->
    case erlang:element(3, Cache) =< 0 of
        true ->
            nil;

        false ->
            ets:insert(erlang:element(2, Cache), {Key, Status, telega@internal@utils:current_time_ms() + erlang:element(3, Cache)}),
            sweep_if_crowded(Cache)
    end.

-spec classify(telega@model@types:chat_member()) -> binary().
classify(Member) ->
    case Member of
        {chat_member_owner_chat_member, _} ->
            ~"owner";

        {chat_member_administrator_chat_member, _} ->
            ~"admin";

        _ ->
            ~"member"
    end.

-spec query_status(telega@client:telegram_client(), integer(), integer()) -> {ok, binary()} | {error, telega@error:telega_error()}.
query_status(Client, Chat_id, User_id) ->
    _pipe = telega@api:get_chat_member(Client, {get_chat_member_parameters, {int, Chat_id}, User_id}),
    gleam@result:map(_pipe, fun classify/1).

-spec cache_get(role_cache(), binary()) -> gleam@option:option(binary()).
cache_get(Cache, Key) ->
    case erlang:element(3, Cache) =< 0 of
        true ->
            none;

        false ->
            case ets:lookup(erlang:element(2, Cache), Key) of
                [{_, Status, Expires_at} | _] ->
                    case telega@internal@utils:current_time_ms() < Expires_at of
                        true ->
                            {some, Status};

                        false ->
                            ets:delete(erlang:element(2, Cache), Key),
                            none
                    end;

                _ ->
                    none
            end
    end.

-spec status_of(role_cache(), telega@client:telegram_client(), integer(), integer()) -> binary().
status_of(Cache, Client, Chat_id, User_id) ->
    Key = <<<<(erlang:integer_to_binary(Chat_id))/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(User_id))/binary>>,
    case cache_get(Cache, Key) of
        {some, Status} ->
            Status;

        none ->
            case query_status(Client, Chat_id, User_id) of
                {ok, Status@1} ->
                    cache_put(Cache, Key, Status@1),
                    Status@1;

                {error, _} ->
                    ~"member"
            end
    end.

-spec is_admin(role_cache(), telega@client:telegram_client(), integer(), integer()) -> boolean().
-doc(~" `True` if the user is an administrator or the owner of the chat.").
is_admin(Cache, Client, Chat_id, User_id) ->
    Status = status_of(Cache, Client, Chat_id, User_id),
    (Status =:= ~"owner") orelse (Status =:= ~"admin").

-spec is_owner(role_cache(), telega@client:telegram_client(), integer(), integer()) -> boolean().
-doc(~" `True` if the user is the owner (creator) of the chat.").
is_owner(Cache, Client, Chat_id, User_id) ->
    status_of(Cache, Client, Chat_id, User_id) =:= ~"owner".

-spec ensure_admin(telega@context:context(BWMN, BWMO, BWMP), role_cache(), fun((telega@context:context(BWMN, BWMO, BWMP)) -> {ok, telega@context:context(BWMN, BWMO, BWMP)} | {error, BWMO}), fun((telega@context:context(BWMN, BWMO, BWMP)) -> {ok, telega@context:context(BWMN, BWMO, BWMP)} | {error, BWMO})) -> {ok, telega@context:context(BWMN, BWMO, BWMP)} | {error, BWMO}.
-doc(~" `use`-friendly guard: run `next` only if the user is an admin/owner of the
 current chat, otherwise run `on_denied`.

 ```gleam
 use ctx <- roles.ensure_admin(ctx, cache, on_denied: deny)
 // admin-only body
 ```").
ensure_admin(Ctx, Cache, On_denied, Next) ->
    case is_admin(Cache, erlang:element(5, erlang:element(4, Ctx)), erlang:element(3, erlang:element(3, Ctx)), erlang:element(2, erlang:element(3, Ctx))) of
        true ->
            Next(Ctx);

        false ->
            On_denied(Ctx)
    end.

-spec ensure_owner(telega@context:context(BWNO, BWNP, BWNQ), role_cache(), fun((telega@context:context(BWNO, BWNP, BWNQ)) -> {ok, telega@context:context(BWNO, BWNP, BWNQ)} | {error, BWNP}), fun((telega@context:context(BWNO, BWNP, BWNQ)) -> {ok, telega@context:context(BWNO, BWNP, BWNQ)} | {error, BWNP})) -> {ok, telega@context:context(BWNO, BWNP, BWNQ)} | {error, BWNP}.
-doc(~" `use`-friendly guard: run `next` only if the user owns the current chat,
 otherwise run `on_denied`.").
ensure_owner(Ctx, Cache, On_denied, Next) ->
    case is_owner(Cache, erlang:element(5, erlang:element(4, Ctx)), erlang:element(3, erlang:element(3, Ctx)), erlang:element(2, erlang:element(3, Ctx))) of
        true ->
            Next(Ctx);

        false ->
            On_denied(Ctx)
    end.

-spec require_admin(role_cache(), fun((telega@context:context(BWOP, BWOQ, BWOR)) -> {ok, telega@context:context(BWOP, BWOQ, BWOR)} | {error, BWOQ})) -> fun((fun((telega@context:context(BWOP, BWOQ, BWOR), telega@update:update()) -> {ok, telega@context:context(BWOP, BWOQ, BWOR)} | {error, BWOQ})) -> fun((telega@context:context(BWOP, BWOQ, BWOR), telega@update:update()) -> {ok, telega@context:context(BWOP, BWOQ, BWOR)} | {error, BWOQ})).
-doc(~" Router middleware that gates every route on admin/owner status. Non-admins
 are handed to `on_denied` instead of the matched handler.

 Apply it to a dedicated admin sub-router and compose it with your main
 router so only those routes are gated:

 ```gleam
 let admin =
   router.new(\"admin\")
   |> router.use_middleware(roles.require_admin(cache:, on_denied: deny))
   |> router.on_command(\"ban\", ban_handler)

 // composed — pass it with `telega.router`
 router.compose(main_router, admin)
 ```").
require_admin(Cache, On_denied) ->
    fun(Handler) ->
        fun(Ctx, Upd) ->
            case is_admin(Cache, erlang:element(5, erlang:element(4, Ctx)), erlang:element(3, Upd), erlang:element(2, Upd)) of
                true ->
                    Handler(Ctx, Upd);

                false ->
                    On_denied(Ctx)
            end
        end
    end.

-spec require_owner(role_cache(), fun((telega@context:context(BWPD, BWPE, BWPF)) -> {ok, telega@context:context(BWPD, BWPE, BWPF)} | {error, BWPE})) -> fun((fun((telega@context:context(BWPD, BWPE, BWPF), telega@update:update()) -> {ok, telega@context:context(BWPD, BWPE, BWPF)} | {error, BWPE})) -> fun((telega@context:context(BWPD, BWPE, BWPF), telega@update:update()) -> {ok, telega@context:context(BWPD, BWPE, BWPF)} | {error, BWPE})).
-doc(~" Router middleware that gates every route on owner (creator) status.").
require_owner(Cache, On_denied) ->
    fun(Handler) ->
        fun(Ctx, Upd) ->
            case is_owner(Cache, erlang:element(5, erlang:element(4, Ctx)), erlang:element(3, Upd), erlang:element(2, Upd)) of
                true ->
                    Handler(Ctx, Upd);

                false ->
                    On_denied(Ctx)
            end
        end
    end.

