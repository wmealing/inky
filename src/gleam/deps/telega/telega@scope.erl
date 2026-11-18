-module(telega@scope).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, put/3, get/2, has/2, erase/2, clear/1]).
-export_type([scope/0, key/1]).
-moduledoc(~" Per-update scratch space carried by [`Context`](bot.html#Context).

 Some things a handler does have to be visible to code that never receives
 the handler's return value: the dialog engine has to know whether the
 user's `on_action` already answered the callback query, an API transformer
 deep inside the client has to know whether this particular call opted out
 of the webhook-reply claim, an i18n middleware has to hand the resolved
 locale to `t(ctx, ...)` calls nested anywhere below it.

 A `Scope` is the explicit place for exactly that. It is created once per
 update, travels in `ctx.scope` (so every copy of the context — including
 `Context(..ctx, session:)` — shares it), and is dropped when the update is
 handled. Slots live in the process dictionary of the chat instance under a
 namespace unique to the scope, which is what makes a leftover flag from an
 earlier update unreadable rather than merely unlikely.

 A slot is named by a typed [`Key`](#Key), so a read and a write agree on
 the value's type by construction:

 ```gleam
 const locale_key: scope.Key(String) = scope.Key(\"my_bot/locale\")

 pub fn set_locale(ctx: Context(s, e, d), locale: String) -> Nil {
   scope.put(ctx.scope, locale_key, locale)
 }

 pub fn locale(ctx: Context(s, e, d)) -> String {
   scope.get(ctx.scope, locale_key) |> result.unwrap(\"en\")
 }
 ```

 Name keys after the module that owns them (`\"my_bot/locale\"`, not
 `\"locale\"`): a scope is one flat namespace shared by the library, your
 bot, and any middleware, and one name used at two different types is the
 single way to get a value back that is not the one you stored.

 A scope is *not* a place for application state: the session is per-user
 persisted state, `telega/store` is chat/user/global state, `dependencies`
 are services. It holds only what is true of the update being handled, and
 only for as long as that update is.

 A scope belongs to the process handling the update. Reading it from a
 process you spawned yourself finds nothing rather than what the spawning
 handler put there.").

-opaque scope() :: {scope, binary()}.

-type key(ACIV) :: {key, binary()} | {gleam_phantom, ACIV}.

-spec new() -> scope().
-doc(~" A fresh scope, sharing slots with no other scope alive or dead.

 The runtime creates one per update; call this yourself only when you build
 a `Context` by hand.").
new() ->
    {scope, <<<<"telega/scope:"/utf8, (erlang:integer_to_binary(erlang:unique_integer()))/binary>>/binary, ":"/utf8>>}.

-spec index_key(scope()) -> binary().
index_key(Scope) ->
    <<(erlang:element(2, Scope))/binary, "__slots"/utf8>>.

-spec slots(scope()) -> list(binary()).
-doc(~" Which slots this scope has filled. Presence is settled by this index and
 not by the stored term, so a slot holding `None` — or any other value that
 looks like an empty one — is still a filled slot.").
slots(Scope) ->
    _pipe = erlang:get(index_key(Scope)),
    _pipe@1 = gleam@dynamic@decode:run(_pipe, gleam@dynamic@decode:list({decoder, fun gleam@dynamic@decode:decode_string/1})),
    gleam@result:unwrap(_pipe@1, []).

-spec slot(scope(), key(any())) -> binary().
slot(Scope, Key) ->
    <<(erlang:element(2, Scope))/binary, (erlang:element(2, Key))/binary>>.

-spec put(scope(), key(ACIW), ACIW) -> nil.
-doc(~" Store `value` in `key`'s slot, replacing whatever was there.").
put(Scope, Key, Value) ->
    Slot = slot(Scope, Key),
    _ = erlang:put(index_key(Scope), begin
        _pipe = [Slot | slots(Scope)],
        gleam@list:unique(_pipe)
    end),
    _ = erlang:put(Slot, Value),
    nil.

-spec get(scope(), key(ACIY)) -> {ok, ACIY} | {error, nil}.
-doc(~" Read `key`'s slot back. `Error(Nil)` when this scope never filled it.").
get(Scope, Key) ->
    Slot = slot(Scope, Key),
    gleam@bool:guard(not gleam@list:contains(slots(Scope), Slot), {error, nil}, fun() ->
        {ok, gleam_stdlib:identity(erlang:get(Slot))}
    end).

-spec has(scope(), key(any())) -> boolean().
-doc(~" Whether this scope has filled `key`'s slot.").
has(Scope, Key) ->
    gleam@list:contains(slots(Scope), slot(Scope, Key)).

-spec erase(scope(), key(any())) -> nil.
-doc(~" Empty one slot.").
erase(Scope, Key) ->
    Slot = slot(Scope, Key),
    _ = erlang:erase(Slot),
    _ = erlang:put(index_key(Scope), begin
        _pipe = slots(Scope),
        gleam@list:filter(_pipe, fun(S) ->
            S /= Slot
        end)
    end),
    nil.

-spec clear(scope()) -> nil.
-doc(~" Empty the whole scope. The runtime calls this once the update is handled,
 which is what keeps a long-lived chat instance's process dictionary from
 growing one namespace per update. A cleared scope is still usable.").
clear(Scope) ->
    gleam@list:each(slots(Scope), fun erlang:erase/1),
    _ = erlang:erase(index_key(Scope)),
    nil.

