-module(telega@broadcast).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/3, new_from_iterator/3, send_text/3, with_rate/3, with_on_progress/2, start/1, await/2, cancel/1, progress/1, run/1]).
-export_type([broadcast/1, source/0, broadcast_progress/0, broadcast_report/1, broadcast_handle/1, msg/1, state/1]).
-moduledoc(~" Mass messaging with pacing, result classification and reports —
 the answer to \"how do I send a message to all my users?\" without
 tripping over Telegram's rate limits or losing track of who
 actually got the message.

 A broadcast sends to a list (or a stream) of chat ids sequentially,
 paced below Telegram's limit, and classifies every result:

 - `sent` — delivered, with the value returned by the send function
 - `blocked` — undeliverable: the user blocked the bot, was deactivated,
   kicked the bot, or the chat is unknown to Telegram
 - `failed` — everything else after retries

 ```gleam
 import telega/broadcast

 let assert Ok(report) =
   broadcast.send_text(client:, chat_ids:, text: \"Big news!\")
   |> broadcast.run

 // undeliverable chats — stop sending to them
 mark_as_dead(report.blocked)
 ```

 ## Telegram's limits

 Telegram allows bots roughly **30 messages per second** across all
 chats (and ~20 messages per minute into the same group). Exceeding
 it earns HTTP 429 responses and, if you keep pushing, longer and
 longer cooldowns.

 The broadcast default is **25 messages per 1000 ms** — a deliberate
 safety margin. Tune it with `with_rate`:

 ```gleam
 broadcast.send_text(client:, chat_ids:, text:)
 |> broadcast.with_rate(rate: 20, window_ms: 1000)
 |> broadcast.run
 ```

 If the client also has a request queue configured
 (`client.new_with_queue` / `client.set_request_queue`), broadcast
 calls go through it too, so the effective rate is the **min** of the
 two limits. The broadcast's own pacing exists so that mass sends are
 throttled even on clients without a queue — and so a broadcast never
 starves interactive traffic by monopolizing the queue's default rule.

 On 429: the client itself retries honoring `parameters.retry_after`.
 A 429 that still reaches the broadcast means Telegram is pushing back
 hard — the broadcast pauses for one full window and retries that
 chat id **once**, then reports it as `failed`.

 ## Custom payloads

 `send_text` is a convenience over `api.send_message`. For anything
 else — photos, invoices, per-user personalization — pass your own
 send function:

 ```gleam
 let send_promo = fn(client, chat_id) {
   api.send_photo(client, parameters: promo_photo_for(chat_id))
 }

 let assert Ok(report) =
   broadcast.new(client:, chat_ids:, send: send_promo)
   |> broadcast.run
 ```

 The function's success value ends up in `report.sent`, so you can
 keep the returned `Message` for later edits or deletion.

 Sends are sequential by design: one send at a time, inside the
 broadcast actor. Concurrency would break pacing.

 ## Streaming recipients from a database

 For large audiences, don't load every chat id into memory — stream
 them in chunks. The broadcast pulls the next chunk when the current
 one is exhausted; return `None` (or an empty chunk) to signal the
 end:

 ```gleam
 let next_page = fn() {
   case load_subscriber_page(db) {
     [] -> None
     chat_ids -> Some(chat_ids)
   }
 }

 let assert Ok(report) =
   broadcast.new_from_iterator(client:, next_chunk: next_page, send: send_promo)
   |> broadcast.run
 ```

 With an iterator source, `BroadcastProgress.total` is `None` — the
 size is unknown upfront.

 ## Background broadcasts: progress and cancellation

 `run` is fine for scripts. In a bot you usually want to start the
 broadcast, answer the admin immediately, and check on it later:

 ```gleam
 let assert Ok(handle) =
   broadcast.send_text(client:, chat_ids:, text:)
   |> broadcast.start

 // From any process, at any time:
 let progress = broadcast.progress(handle)
 broadcast.cancel(handle)
 let assert Ok(report) = broadcast.await(handle, timeout: 60_000)
 ```

 For live progress messages (\"Sending… 250/1000\"), register a
 callback with `with_on_progress`. It runs inside the broadcast actor
 after every processed chat id — keep it cheap, a slow callback slows
 the whole broadcast down.

 ## Blocked-user hygiene

 An undeliverable chat — `error.classify` reads it as `BotBlocked`,
 `BotKicked`, `UserDeactivated`, `ChatNotFound` or `ChatWriteForbidden` —
 stays that way until the user comes back on their own. Every broadcast to
 a dead chat id wastes your rate budget, so treat `report.blocked` as
 a to-do list: mark those chat ids as inactive in your storage,
 exclude them from future broadcasts, and re-activate a user when
 they message the bot again (`/start`).

 `failed` is different — those are transient errors (network,
 server-side 5xx, a 429 that survived retries). Keep those ids and
 retry them in a later broadcast. `error.classify` says which is which
 without reading a single description yourself:

 ```gleam
 use #(chat_id, reason) <- list.each(report.failed)
 case error.classify(reason) {
   error.BotBlocked | error.UserDeactivated -> forget(chat_id)
   error.ChatMigrated(new_chat_id:) -> resend_to(new_chat_id)
   error.TooManyRequests(retry_after:) -> retry_in(chat_id, retry_after)
   _ -> retry_later(chat_id)
 }
 ```").

-opaque broadcast(AZXY) :: {broadcast, telega@client:telegram_client(), source(), fun((telega@client:telegram_client(), integer()) -> {ok, AZXY} | {error, telega@error:telega_error()}), integer(), integer(), gleam@option:option(fun((broadcast_progress()) -> nil))}.

-type source() :: {chat_id_list, list(integer())} | {chunk_iterator, fun(() -> gleam@option:option(list(integer()))), list(integer())}.

-type broadcast_progress() :: {broadcast_progress, gleam@option:option(integer()), integer(), integer(), integer(), integer()}.

-type broadcast_report(AZXZ) :: {broadcast_report, list({integer(), AZXZ}), list(integer()), list({integer(), telega@error:telega_error()}), integer(), boolean()}.

-opaque broadcast_handle(AZYA) :: {broadcast_handle, gleam@erlang@process:subject(msg(AZYA))}.

-type msg(AZYB) :: send_next | cancel | {get_progress, gleam@erlang@process:subject(broadcast_progress())} | {await, gleam@erlang@process:subject(broadcast_report(AZYB))}.

-type state(AZYC) :: {state, telega@client:telegram_client(), source(), fun((telega@client:telegram_client(), integer()) -> {ok, AZYC} | {error, telega@error:telega_error()}), integer(), integer(), gleam@option:option(fun((broadcast_progress()) -> nil)), gleam@option:option(integer()), gleam@option:option(integer()), list({integer(), AZYC}), list(integer()), list({integer(), telega@error:telega_error()}), integer(), integer(), integer(), list(gleam@erlang@process:subject(broadcast_report(AZYC))), gleam@option:option(broadcast_report(AZYC)), gleam@erlang@process:subject(msg(AZYC))}.

-spec new(telega@client:telegram_client(), list(integer()), fun((telega@client:telegram_client(), integer()) -> {ok, AZYE} | {error, telega@error:telega_error()})) -> broadcast(AZYE).
-doc(~" Create a broadcast for a known list of chat ids.

 The send function is called once per chat id (twice on a 429 that
 survived the client's retries) inside the broadcast actor.").
new(Client, Chat_ids, Send) ->
    {broadcast, Client, {chat_id_list, Chat_ids}, Send, 25, 1000, none}.

-spec new_from_iterator(telega@client:telegram_client(), fun(() -> gleam@option:option(list(integer()))), fun((telega@client:telegram_client(), integer()) -> {ok, AZYK} | {error, telega@error:telega_error()})) -> broadcast(AZYK).
-doc(~" Create a broadcast that pulls chat ids in chunks — for streaming
 millions of recipients from a database without loading them all
 into memory.

 The next chunk is requested (inside the broadcast actor) when the
 current one is exhausted. Return `None` — or an empty chunk — to
 signal the end of the stream.").
new_from_iterator(Client, Next_chunk, Send) ->
    {broadcast, Client, {chunk_iterator, Next_chunk, []}, Send, 25, 1000, none}.

-spec send_text(telega@client:telegram_client(), list(integer()), binary()) -> broadcast(telega@model@types:message()).
-doc(~" Convenience broadcast sending the same text to every chat id
 via `sendMessage`.").
send_text(Client, Chat_ids, Text) ->
    new(Client, Chat_ids, fun(Client@1, Chat_id) ->
        telega@api:send_message(Client@1, {send_message_parameters, none, {int, Chat_id}, none, Text, none, none, none, none, none, none, none, none, none, none, none, none})
    end).

-spec with_rate(broadcast(AZYQ), integer(), integer()) -> broadcast(AZYQ).
-doc(~" Set the pacing: at most `rate` sends per `window_ms` milliseconds.
 Default is 25 per 1000 ms. Values below 1 are clamped to 1.").
with_rate(Broadcast, Rate, Window_ms) ->
    {broadcast, erlang:element(2, Broadcast), erlang:element(3, Broadcast), erlang:element(4, Broadcast), gleam@int:max(Rate, 1), gleam@int:max(Window_ms, 1), erlang:element(7, Broadcast)}.

-spec with_on_progress(broadcast(AZYT), fun((broadcast_progress()) -> nil)) -> broadcast(AZYT).
-doc(~" Set a progress callback, called from the broadcast actor after every
 processed chat id. Keep it cheap — a slow callback slows the broadcast.").
with_on_progress(Broadcast, On_progress) ->
    {broadcast, erlang:element(2, Broadcast), erlang:element(3, Broadcast), erlang:element(4, Broadcast), erlang:element(5, Broadcast), erlang:element(6, Broadcast), {some, On_progress}}.

-spec progress_of(state(any())) -> broadcast_progress().
progress_of(State) ->
    Sent = erlang:length(erlang:element(10, State)),
    Blocked = erlang:length(erlang:element(11, State)),
    Failed = erlang:length(erlang:element(12, State)),
    {broadcast_progress, erlang:element(8, State), (Sent + Blocked) + Failed, Sent, Blocked, Failed}.

-spec finish(state(BAAT), boolean()) -> gleam@otp@actor:next(state(BAAT), msg(BAAT)).
finish(State, Cancelled) ->
    Report = {broadcast_report, lists:reverse(erlang:element(10, State)), lists:reverse(erlang:element(11, State)), lists:reverse(erlang:element(12, State)), telega@internal@utils:current_time_ms() - erlang:element(15, State), Cancelled},
    gleam@list:each(erlang:element(16, State), fun(_capture) ->
        gleam@erlang@process:send(_capture, Report)
    end),
    gleam@otp@actor:continue({state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State), erlang:element(12, State), erlang:element(13, State), erlang:element(14, State), erlang:element(15, State), [], {some, Report}, erlang:element(18, State)}).

-spec record(state(BAAN)) -> gleam@otp@actor:next(state(BAAN), msg(BAAN)).
record(State) ->
    case erlang:element(7, State) of
        {some, On_progress} ->
            On_progress(progress_of(State));

        none ->
            nil
    end,
    gleam@erlang@process:send(erlang:element(18, State), send_next),
    gleam@otp@actor:continue(State).

-spec send_to_chat(state(BAAH), integer()) -> gleam@otp@actor:next(state(BAAH), msg(BAAH)).
send_to_chat(State, Chat_id) ->
    Is_retry = erlang:element(9, State) =:= {some, Chat_id},
    State@1 = {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), none, erlang:element(10, State), erlang:element(11, State), erlang:element(12, State), erlang:element(13, State), erlang:element(14, State) + 1, erlang:element(15, State), erlang:element(16, State), erlang:element(17, State), erlang:element(18, State)},
    case (erlang:element(4, State@1))(erlang:element(2, State@1), Chat_id) of
        {ok, Value} ->
            record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), [{Chat_id, Value} | erlang:element(10, State@1)], erlang:element(11, State@1), erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

        {error, Reason} ->
            case {telega@error:classify(Reason), Is_retry} of
                {{too_many_requests, _}, false} ->
                    State@2 = {state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), {some, Chat_id}, erlang:element(10, State@1), erlang:element(11, State@1), erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)},
                    gleam@erlang@process:send_after(erlang:element(18, State@2), erlang:element(6, State@2), send_next),
                    gleam@otp@actor:continue(State@2);

                {bot_blocked, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), [Chat_id | erlang:element(11, State@1)], erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

                {bot_kicked, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), [Chat_id | erlang:element(11, State@1)], erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

                {user_deactivated, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), [Chat_id | erlang:element(11, State@1)], erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

                {chat_not_found, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), [Chat_id | erlang:element(11, State@1)], erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

                {chat_write_forbidden, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), [Chat_id | erlang:element(11, State@1)], erlang:element(12, State@1), erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)});

                {_, _} ->
                    record({state, erlang:element(2, State@1), erlang:element(3, State@1), erlang:element(4, State@1), erlang:element(5, State@1), erlang:element(6, State@1), erlang:element(7, State@1), erlang:element(8, State@1), erlang:element(9, State@1), erlang:element(10, State@1), erlang:element(11, State@1), [{Chat_id, Reason} | erlang:element(12, State@1)], erlang:element(13, State@1), erlang:element(14, State@1), erlang:element(15, State@1), erlang:element(16, State@1), erlang:element(17, State@1), erlang:element(18, State@1)})
            end
    end.

-spec pull(source()) -> {gleam@option:option(integer()), source()}.
pull(Source) ->
    case Source of
        {chat_id_list, []} ->
            {none, Source};

        {chat_id_list, [Chat_id | Rest]} ->
            {{some, Chat_id}, {chat_id_list, Rest}};

        {chunk_iterator, Next_chunk, [Chat_id@1 | Rest@1]} ->
            {{some, Chat_id@1}, {chunk_iterator, Next_chunk, Rest@1}};

        {chunk_iterator, Next_chunk@1, []} ->
            case Next_chunk@1() of
                {some, [Chat_id@2 | Rest@2]} ->
                    {{some, Chat_id@2}, {chunk_iterator, Next_chunk@1, Rest@2}};

                {some, []} ->
                    {none, Source};

                none ->
                    {none, Source}
            end
    end.

-spec next_chat_id(state(BAAC)) -> {gleam@option:option(integer()), state(BAAC)}.
next_chat_id(State) ->
    case erlang:element(9, State) of
        {some, Chat_id} ->
            {{some, Chat_id}, State};

        none ->
            {Chat_id@1, Source} = pull(erlang:element(3, State)),
            {Chat_id@1, {state, erlang:element(2, State), Source, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State), erlang:element(12, State), erlang:element(13, State), erlang:element(14, State), erlang:element(15, State), erlang:element(16, State), erlang:element(17, State), erlang:element(18, State)}}
    end.

-spec handle_send_next(state(AZZW)) -> gleam@otp@actor:next(state(AZZW), msg(AZZW)).
handle_send_next(State) ->
    case erlang:element(17, State) of
        {some, _} ->
            gleam@otp@actor:continue(State);

        none ->
            Now = telega@internal@utils:current_time_ms(),
            State@1 = case (Now - erlang:element(13, State)) >= erlang:element(6, State) of
                true ->
                    {state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State), erlang:element(12, State), Now, 0, erlang:element(15, State), erlang:element(16, State), erlang:element(17, State), erlang:element(18, State)};

                false ->
                    State
            end,
            case erlang:element(14, State@1) >= erlang:element(5, State@1) of
                true ->
                    Wait = (erlang:element(13, State@1) + erlang:element(6, State@1)) - Now,
                    gleam@erlang@process:send_after(erlang:element(18, State@1), gleam@int:max(Wait, 1), send_next),
                    gleam@otp@actor:continue(State@1);

                false ->
                    case next_chat_id(State@1) of
                        {none, State@2} ->
                            finish(State@2, false);

                        {{some, Chat_id}, State@3} ->
                            send_to_chat(State@3, Chat_id)
                    end
            end
    end.

-spec handle_message(state(AZZP), msg(AZZP)) -> gleam@otp@actor:next(state(AZZP), msg(AZZP)).
handle_message(State, Message) ->
    case Message of
        send_next ->
            handle_send_next(State);

        cancel ->
            case erlang:element(17, State) of
                {some, _} ->
                    gleam@otp@actor:continue(State);

                none ->
                    finish(State, true)
            end;

        {get_progress, Reply_to} ->
            gleam@erlang@process:send(Reply_to, progress_of(State)),
            gleam@otp@actor:continue(State);

        {await, Reply_to@1} ->
            case erlang:element(17, State) of
                {some, Report} ->
                    gleam@erlang@process:send(Reply_to@1, Report),
                    gleam@otp@actor:continue(State);

                none ->
                    gleam@otp@actor:continue({state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State), erlang:element(9, State), erlang:element(10, State), erlang:element(11, State), erlang:element(12, State), erlang:element(13, State), erlang:element(14, State), erlang:element(15, State), [Reply_to@1 | erlang:element(16, State)], erlang:element(17, State), erlang:element(18, State)})
            end
    end.

-spec start(broadcast(AZYW)) -> {ok, broadcast_handle(AZYW)} | {error, telega@error:telega_error()}.
-doc(~" Start the broadcast in a background actor and return a handle.").
start(Broadcast) ->
    {broadcast, Client, Source, Send, Rate, Window_ms, On_progress} = Broadcast,
    Total = case Source of
        {chat_id_list, Chat_ids} ->
            {some, erlang:length(Chat_ids)};

        {chunk_iterator, _, _} ->
            none
    end,
    _pipe = gleam@otp@actor:new_with_initialiser(1000, fun(Self) ->
        Now = telega@internal@utils:current_time_ms(),
        Initial_state = {state, Client, Source, Send, Rate, Window_ms, On_progress, Total, none, [], [], [], Now, 0, Now, [], none, Self},
        gleam@erlang@process:send(Self, send_next),
        _pipe@1 = gleam@otp@actor:initialised(Initial_state),
        _pipe@2 = gleam@otp@actor:returning(_pipe@1, Self),
        {ok, _pipe@2}
    end),
    _pipe@1 = gleam@otp@actor:on_message(_pipe, fun handle_message/2),
    _pipe@2 = gleam@otp@actor:start(_pipe@1),
    _pipe@3 = gleam@result:map(_pipe@2, fun(Started) ->
        {broadcast_handle, erlang:element(3, Started)}
    end),
    gleam@result:map_error(_pipe@3, fun(Reason) ->
        {actor_error, <<"Failed to start broadcast: "/utf8, (gleam@string:inspect(Reason))/binary>>}
    end).

-spec await(broadcast_handle(AZZB), integer()) -> {ok, broadcast_report(AZZB)} | {error, telega@error:telega_error()}.
-doc(~" Wait for the broadcast to finish and return the report.
 Returns an error if it does not finish within `timeout` milliseconds
 (the broadcast itself keeps running).").
await(Handle, Timeout) ->
    Reply_subject = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(erlang:element(2, Handle), {await, Reply_subject}),
    _pipe = gleam@erlang@process:'receive'(Reply_subject, Timeout),
    gleam@result:map_error(_pipe, fun(_) ->
        {actor_error, ~"Broadcast await timed out"}
    end).

-spec cancel(broadcast_handle(any())) -> nil.
-doc(~" Stop the broadcast. Recipients not yet contacted stay untouched,
 the report is finalized with `cancelled: True`. Cancelling a finished
 broadcast is a no-op.").
cancel(Handle) ->
    gleam@erlang@process:send(erlang:element(2, Handle), cancel).

-spec progress(broadcast_handle(any())) -> broadcast_progress().
-doc(~" Get a progress snapshot of the broadcast.").
progress(Handle) ->
    Reply_subject = gleam@erlang@process:new_subject(),
    gleam@erlang@process:send(erlang:element(2, Handle), {get_progress, Reply_subject}),
    case gleam@erlang@process:'receive'(Reply_subject, 1000) of
        {ok, Progress} ->
            Progress;

        {error, _} ->
            {broadcast_progress, none, 0, 0, 0, 0}
    end.

-spec run(broadcast(AZZK)) -> {ok, broadcast_report(AZZK)} | {error, telega@error:telega_error()}.
-doc(~" Run the broadcast to completion: `start` + `await` forever.
 Convenient for scripts and one-off jobs.").
run(Broadcast) ->
    gleam@result:'try'(start(Broadcast), fun(Handle) ->
        Reply_subject = gleam@erlang@process:new_subject(),
        gleam@erlang@process:send(erlang:element(2, Handle), {await, Reply_subject}),
        {ok, gleam_erlang_ffi:'receive'(Reply_subject)}
    end).

