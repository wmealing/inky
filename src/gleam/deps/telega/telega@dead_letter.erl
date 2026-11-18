-module(telega@dead_letter).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/4, key_for/1, record/3, read/2, list/1, drop/2]).
-export_type([dead_letters/0, dead_letter/0]).
-moduledoc(~" Updates that crashed the chat instance handling them.

 A handler that panics takes its chat instance down with it. The bot actor
 already notices (it monitors every instance it dispatched to) and answers
 the poller or the webhook for the update the instance never finished — but
 the update itself is gone, and with it any chance of finding out what the
 bot was asked to do.

 A dead-letter queue keeps it. Give the bot a `KeyValueStorage` with
 [`telega.with_dead_letters`](telega.html#with_dead_letters) and every
 update whose instance crashed is written under the `dlq:` prefix as the
 raw JSON Telegram sent, together with the reason. Read them back with
 [`telega.dead_letters`](telega.html#dead_letters), re-dispatch them with
 [`telega.replay_dead_letters`](telega.html#replay_dead_letters) once the
 bug is fixed, and drop them with [`telega.drop_dead_letter`].

 ```gleam
 let storage = storage.new(...)

 telega.new(api_client)
 |> telega.router(router)
 |> telega.with_dead_letters(storage.dead_letters_from_storage(storage, ttl: None))
 |> telega.start()
 ```

 Writing is **fire-and-forget in a spawned process**: the bot actor is the
 only dispatcher a bot has, and a wedged storage backend must not be able
 to stop it. A write that fails is logged and the letter is lost — the
 queue is a debugging aid, not a durable inbox.

 Entries are keyed by `update_id`, so a replayed update that crashes again
 overwrites its own entry instead of growing the queue.").

-opaque dead_letters() :: {dead_letters, fun((binary(), binary()) -> {ok, nil} | {error, binary()}), fun(() -> {ok, list(binary())} | {error, binary()}), fun((binary()) -> {ok, gleam@option:option(binary())} | {error, binary()}), fun((binary()) -> {ok, nil} | {error, binary()})}.

-type dead_letter() :: {dead_letter, binary(), telega@model@types:update(), binary()}.

-spec new(fun((binary(), binary()) -> {ok, nil} | {error, binary()}), fun(() -> {ok, list(binary())} | {error, binary()}), fun((binary()) -> {ok, gleam@option:option(binary())} | {error, binary()}), fun((binary()) -> {ok, nil} | {error, binary()})) -> dead_letters().
-doc(~" Build a queue out of four storage primitives. Backends live in
 `telega/storage`; this is the seam a custom one plugs into.").
new(Put, Keys, Read, Drop) ->
    {dead_letters, Put, Keys, Read, Drop}.

-spec key_for(telega@model@types:update()) -> binary().
-doc(~" The key an update is stored under.").
key_for(Update) ->
    <<"dlq:"/utf8, (erlang:integer_to_binary(erlang:element(2, Update)))/binary>>.

-spec record(dead_letters(), telega@model@types:update(), binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Store one update. Called by the bot actor when a chat instance goes down
 with work still in flight.").
record(Letters, Update, Reason) ->
    Payload = begin
        _pipe = gleam@json:object([{~"reason", gleam@json:string(Reason)}, {~"update", telega@model@encoder:encode_update(Update)}]),
        gleam@json:to_string(_pipe)
    end,
    (erlang:element(2, Letters))(key_for(Update), Payload).

-spec envelope_decoder() -> gleam@dynamic@decode:decoder({binary(), telega@model@types:update()}).
envelope_decoder() ->
    gleam@dynamic@decode:field(~"reason", {decoder, fun gleam@dynamic@decode:decode_string/1}, fun(Reason) ->
        gleam@dynamic@decode:field(~"update", telega@model@decoder:update_decoder(), fun(Update) ->
            gleam@dynamic@decode:success({Reason, Update})
        end)
    end).

-spec read(dead_letters(), binary()) -> {ok, dead_letter()} | {error, binary()}.
-doc(~" Read one letter back by its storage key.").
read(Letters, Key) ->
    gleam@result:'try'((erlang:element(4, Letters))(Key), fun(Stored) ->
        gleam@result:'try'(gleam@option:to_result(Stored, ~"not found"), fun(Raw) ->
            gleam@result:'try'(begin
                _pipe = gleam@json:parse(Raw, envelope_decoder()),
                gleam@result:map_error(_pipe, fun gleam@string:inspect/1)
            end, fun(Decoded) ->
                {Reason, Update} = Decoded,
                {ok, {dead_letter, Key, Update, Reason}}
            end)
        end)
    end).

-spec key_id(binary()) -> integer().
key_id(Key) ->
    _pipe = Key,
    _pipe@1 = gleam@string:drop_start(_pipe, string:length(~"dlq:")),
    _pipe@2 = gleam_stdlib:parse_int(_pipe@1),
    gleam@result:unwrap(_pipe@2, 0).

-spec compare_keys(binary(), binary()) -> gleam@order:order().
-doc(~" Sort by the numeric `update_id` rather than by the key's text, so `dlq:9`
 comes before `dlq:10` — replay order is the order Telegram sent them in.").
compare_keys(Left, Right) ->
    gleam@int:compare(key_id(Left), key_id(Right)).

-spec list(dead_letters()) -> {ok, {list(dead_letter()), list(binary())}} | {error, binary()}.
-doc(~" Every stored letter, oldest `update_id` first.

 A payload that will not decode is reported in the `Error` list rather than
 silently skipped — a queue that quietly drops what it cannot read is worse
 than no queue.").
list(Letters) ->
    gleam@result:'try'((erlang:element(3, Letters))(), fun(Keys) ->
        {Found, Failed} = begin
            _pipe = Keys,
            _pipe@1 = gleam@list:sort(_pipe, fun compare_keys/2),
            gleam@list:fold(_pipe@1, {[], []}, fun(Acc, Key) ->
                {Found@1, Failed@1} = Acc,
                case read(Letters, Key) of
                    {ok, Letter} ->
                        {[Letter | Found@1], Failed@1};

                    {error, Reason} ->
                        {Found@1, [<<<<Key/binary, ": "/utf8>>/binary, Reason/binary>> | Failed@1]}
                end
            end)
        end,
        {ok, {lists:reverse(Found), lists:reverse(Failed)}}
    end).

-spec drop(dead_letters(), binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Forget one letter.").
drop(Letters, Key) ->
    (erlang:element(5, Letters))(Key).

