-module(telega@store).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([custom/5, chat_data/4, user_data/4, global_data/5, with_ttl/2, key/2, get_at/2, get/2, set_at/3, set/3, update_at/3, update/3, delete_at/2, delete/2]).
-export_type([store/2]).
-moduledoc(~" Shared state that is **not** the session: data keyed by chat, by user, or
 by nothing at all.

 A session belongs to one chat instance — one `{chat_id}:{from_id}` pair by
 default — and is loaded once when that instance starts. That is exactly
 wrong for state several instances share: a group counter every member
 bumps, a chat-wide language, a global feature flag. Cached per instance it
 would go stale the moment another member wrote it.

 So a `Store` is not cached. Every read goes to the backend and every write
 goes straight back, which is what makes concurrent readers correct. In
 exchange each access costs a storage round-trip, so put per-user state
 that only its own handlers touch in the session, and reach for a store for
 the things the session cannot express.

 ```gleam
 // One counter per chat, shared by everyone in it.
 let counters =
   store.chat_data(
     storage: ets_storage,
     encode: json.int,
     decode: decode.int,
     default: fn() { 0 },
   )

 fn handle_message(ctx, _msg) {
   use total <- result.try(
     store.update(ctx, counters, fn(n) { n + 1 })
     |> result.map_error(StorageError),
   )
   reply.with_text(ctx, \"messages here: \" <> int.to_string(total))
 }
 ```

 Stores are plain values: build one at startup, put it in `dependencies`
 (or a module constant) and hand it to whichever handlers need it. Nothing
 needs to be registered on the builder.

 `update` is safe to race: it writes through the backend's
 `compare_and_set`, and when another instance — on this node or another —
 changed the key in between, it reads again and reapplies your function.
 Two members bumping the same counter at once both land.").

-opaque store(BWSM, BWSN) :: {store, fun((telega@update:update()) -> binary()), fun((BWSM) -> gleam@json:json()), gleam@dynamic@decode:decoder(BWSM), fun(() -> BWSM), telega@storage:key_value_storage(BWSN), gleam@option:option(integer())}.

-spec custom(fun((telega@update:update()) -> binary()), telega@storage:key_value_storage(BWTG), fun((BWTI) -> gleam@json:json()), gleam@dynamic@decode:decoder(BWTI), fun(() -> BWTI)) -> store(BWTI, BWTG).
-doc(~" A store keyed by anything the update can answer — a forum topic, a business
 connection, the chat's owner.").
custom(Key_of, Storage, Encode, Decoder, Default) ->
    {store, Key_of, Encode, Decoder, Default, Storage, none}.

-spec chat_data(telega@storage:key_value_storage(BWSO), fun((BWSQ) -> gleam@json:json()), gleam@dynamic@decode:decoder(BWSQ), fun(() -> BWSQ)) -> store(BWSQ, BWSO).
-doc(~" One value per chat, keyed `data:chat:{chat_id}` — the group's own state,
 shared by every member.").
chat_data(Storage, Encode, Decoder, Default) ->
    custom(fun telega@bot:chat_session_key/1, Storage, Encode, Decoder, Default).

-spec user_data(telega@storage:key_value_storage(BWSU), fun((BWSW) -> gleam@json:json()), gleam@dynamic@decode:decoder(BWSW), fun(() -> BWSW)) -> store(BWSW, BWSU).
-doc(~" One value per user, keyed `data:user:{from_id}` — state that follows the
 user from chat to chat.

 Updates that carry no user (a poll update, a channel post) key as
 `user:-1`; see `docs/session-serialization.md`.").
user_data(Storage, Encode, Decoder, Default) ->
    custom(fun telega@bot:user_session_key/1, Storage, Encode, Decoder, Default).

-spec global_data(binary(), telega@storage:key_value_storage(BWTA), fun((BWTC) -> gleam@json:json()), gleam@dynamic@decode:decoder(BWTC), fun(() -> BWTC)) -> store(BWTC, BWTA).
-doc(~" One value for the whole bot, keyed `data:global:{name}` — a feature flag, a
 counter of everything, the id of the current broadcast.").
global_data(Name, Storage, Encode, Decoder, Default) ->
    custom(fun(_) ->
        <<"global:"/utf8, Name/binary>>
    end, Storage, Encode, Decoder, Default).

-spec with_ttl(store(BWTM, BWTN), integer()) -> store(BWTM, BWTN).
-doc(~" Expire written values after `ttl_ms` milliseconds.

 Every write renews the entry, so this is \"how long the value may sit
 untouched before the backend drops it\". Once it is gone a read simply
 returns the store's default.").
with_ttl(Store, Ttl_ms) ->
    {store, erlang:element(2, Store), erlang:element(3, Store), erlang:element(4, Store), erlang:element(5, Store), erlang:element(6, Store), {some, Ttl_ms}}.

-spec key(telega@context:context(any(), any(), any()), store(any(), any())) -> binary().
-doc(~" The key this store uses for the update in `ctx`.").
key(Ctx, Store) ->
    (erlang:element(2, Store))(erlang:element(3, Ctx)).

-spec report_decode_error(binary(), gleam@json:decode_error()) -> nil.
report_decode_error(Key, Err) ->
    telega@internal@log:error(<<<<<<"[store] failed to decode the value stored at '"/utf8, Key/binary>>/binary, "' — reading the default instead: "/utf8>>/binary, (gleam@string:inspect(Err))/binary>>),
    telega@telemetry:execute([~"telega", ~"storage", ~"decode_error"], [{~"count", 1}], [{~"kind", {string_value, ~"store"}}, {~"key", {string_value, Key}}]).

-spec read(store(BWUU, BWUV), binary()) -> {ok, {gleam@option:option(binary()), BWUU}} | {error, BWUV}.
-doc(~" The stored string beside the value it decodes to — the string is what a
 `compare_and_set` has to match.").
read(Store, Key) ->
    gleam@result:map((erlang:element(2, erlang:element(6, Store)))(<<"data:"/utf8, Key/binary>>), fun(Raw) ->
        Value = case Raw of
            none ->
                (erlang:element(5, Store))();

            {some, Raw@1} ->
                case gleam@json:parse(Raw@1, erlang:element(4, Store)) of
                    {ok, Value@1} ->
                        Value@1;

                    {error, Err} ->
                        report_decode_error(Key, Err),
                        (erlang:element(5, Store))()
                end
        end,
        {Raw, Value}
    end).

-spec get_at(store(BWUO, BWUP), binary()) -> {ok, BWUO} | {error, BWUP}.
-doc(~" Read the value stored at an explicit key.

 The escape hatch for code with no `Context` to derive one from — a job, a
 migration, an admin command reading another chat's data. The key is the one
 [`key`](#key) would have produced, without the `data:` prefix.").
get_at(Store, Key) ->
    gleam@result:map(read(Store, Key), fun(_use0) ->
        {_, Value} = _use0,
        Value
    end).

-spec get(telega@context:context(any(), any(), any()), store(BWUI, BWUJ)) -> {ok, BWUI} | {error, BWUJ}.
-doc(~" Read the value for this update's key, or the store's default when nothing
 is stored yet.

 A stored value that will not decode is reported (error log plus
 `telega.storage.decode_error` telemetry) and read as absent, the same rule
 sessions follow — the next write overwrites it.").
get(Ctx, Store) ->
    get_at(Store, key(Ctx, Store)).

-spec set_at(store(BWVN, BWVO), binary(), BWVN) -> {ok, nil} | {error, BWVO}.
-doc(~" Write the value at an explicit key. See [`get_at`](#get_at).").
set_at(Store, Key, Value) ->
    Payload = begin
        _pipe = (erlang:element(3, Store))(Value),
        gleam@json:to_string(_pipe)
    end,
    case erlang:element(7, Store) of
        none ->
            (erlang:element(3, erlang:element(6, Store)))(<<"data:"/utf8, Key/binary>>, Payload);

        {some, Ttl} ->
            (erlang:element(4, erlang:element(6, Store)))(<<"data:"/utf8, Key/binary>>, Payload, Ttl)
    end.

-spec set(telega@context:context(any(), any(), any()), store(BWVH, BWVI), BWVH) -> {ok, nil} | {error, BWVI}.
-doc(~" Write the value for this update's key.").
set(Ctx, Store, Value) ->
    set_at(Store, key(Ctx, Store), Value).

-spec update_at(store(BWWF, BWWG), binary(), fun((BWWF) -> BWWF)) -> {ok, BWWF} | {error, BWWG}.
-doc(~" Read-modify-write at an explicit key. See [`get_at`](#get_at).").
update_at(Store, Key, Change) ->
    gleam@result:'try'(read(Store, Key), fun(_use0) ->
        {Raw, Current} = _use0,
        Next = Change(Current),
        Payload = begin
            _pipe = (erlang:element(3, Store))(Next),
            gleam@json:to_string(_pipe)
        end,
        gleam@result:'try'((erlang:element(5, erlang:element(6, Store)))(<<"data:"/utf8, Key/binary>>, Raw, Payload, erlang:element(7, Store)), fun(Written) ->
            case Written of
                true ->
                    {ok, Next};

                false ->
                    update_at(Store, Key, Change)
            end
        end)
    end).

-spec update(telega@context:context(any(), any(), any()), store(BWVZ, BWWA), fun((BWVZ) -> BWVZ)) -> {ok, BWVZ} | {error, BWWA}.
-doc(~" Read, apply `change`, write back, and return the written value.

 The write is a `compare_and_set` against what was read, so a concurrent
 change to the same key is not lost: the read and `change` are repeated on
 the new value until the write lands. `change` must therefore be pure — it
 can run more than once.").
update(Ctx, Store, Change) ->
    update_at(Store, key(Ctx, Store), Change).

-spec delete_at(store(any(), BWWY), binary()) -> {ok, nil} | {error, BWWY}.
-doc(~" Forget the value at an explicit key. See [`get_at`](#get_at).").
delete_at(Store, Key) ->
    (erlang:element(6, erlang:element(6, Store)))(<<"data:"/utf8, Key/binary>>).

-spec delete(telega@context:context(any(), any(), any()), store(any(), BWWS)) -> {ok, nil} | {error, BWWS}.
-doc(~" Forget the value for this update's key. A later read returns the default.").
delete(Ctx, Store) ->
    delete_at(Store, key(Ctx, Store)).

