-module(telega@idempotency).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([deduplicate/2]).
-moduledoc(~" Webhook/update idempotency: drop updates Telegram re-delivers.

 Telegram retries an update (same `update_id`) when it does not receive a
 `200` in time — on a slow response, a redeploy, or a network blip. Without
 deduplication that means a command runs twice, which is a real problem for
 non-idempotent actions (sending an invoice, charging Stars, granting a
 reward).

 `deduplicate` builds a [pre-router middleware](telega.html#use_pre_handler)
 that remembers each `update_id` in a [`KeyValueStorage`](telega/storage.html)
 for a TTL window and stops any update whose id was already seen. Because
 pre-router middleware runs sequentially inside the single bot actor, the
 read-then-write below is race-free even under concurrent re-delivery.

 ```gleam
 import telega
 import telega/idempotency
 import telega/storage/ets

 let assert Ok(store) = ets.new(name: \"telega_dedup\")

 telega.new(api_client)
 |> telega.webhook(url:, path:, secret_token:)
 |> telega.use_pre_handler(idempotency.deduplicate(
   storage: store,
   // Keep ids for an hour — comfortably longer than Telegram's retry window.
   ttl_ms: 3600_000,
 ))
 |> telega.router(router)
 |> telega.start()
 ```

 Use a persistent backend (Postgres/SQLite/Redis) when you run more than one
 bot node or want dedup to survive a restart — the in-memory `ets` store is
 per-node and cleared on VM restart.").

-spec deduplicate(telega@storage:key_value_storage(any()), integer()) -> fun((telega@bot:pre_context(any())) -> telega@bot:pre_router_result()).
-doc(~" Build a pre-router middleware that drops updates whose `update_id` was
 already processed within the last `ttl_ms` milliseconds.

 On a storage error the update is let through (fail-open): processing an
 update twice is recoverable, silently dropping a legitimate one is not.").
deduplicate(Storage, Ttl_ms) ->
    fun(Pre_ctx) ->
        Update_id = erlang:element(2, telega@update:raw(erlang:element(2, Pre_ctx))),
        Key = <<"dedup:"/utf8, (erlang:integer_to_binary(Update_id))/binary>>,
        case (erlang:element(2, Storage))(Key) of
            {ok, {some, _}} ->
                stop;

            {ok, none} ->
                _ = (erlang:element(4, Storage))(Key, ~"1", Ttl_ms),
                telega@bot:proceed();

            {error, _} ->
                telega@bot:proceed()
        end
    end.

