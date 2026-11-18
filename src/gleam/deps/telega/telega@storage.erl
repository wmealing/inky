-module(telega@storage).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([scan_all/2, next_cursor/2, map_error/2, session_settings_from_storage/4, session_settings_from_storage_versioned/6, flow_storage_from_storage/1, flow_storage_from_storage_with_retention/2, dead_letters_from_storage/2]).
-export_type([key_value_storage/1, envelope/0]).
-moduledoc(~" Unified key-value storage contract shared by sessions and flows.

 `KeyValueStorage` is the single low-level contract that every backend
 implements (ETS in core; Postgres/SQLite/Redis as separate packages).
 Values are opaque `String`s — callers serialize to/from JSON themselves.

 The two bridges below derive the higher-level `SessionSettings` and
 `FlowStorage` contracts from a single `KeyValueStorage`, so a bot only
 needs to wire up one backend for both sessions and flows.").

-type key_value_storage(BLXM) :: {key_value_storage, fun((binary()) -> {ok, gleam@option:option(binary())} | {error, BLXM}), fun((binary(), binary()) -> {ok, nil} | {error, BLXM}), fun((binary(), binary(), integer()) -> {ok, nil} | {error, BLXM}), fun((binary(), gleam@option:option(binary()), binary(), gleam@option:option(integer())) -> {ok, boolean()} | {error, BLXM}), fun((binary()) -> {ok, nil} | {error, BLXM}), fun((binary(), gleam@option:option(binary()), integer()) -> {ok, {list(binary()), gleam@option:option(binary())}} | {error, BLXM})}.

-type envelope() :: {envelope, integer(), gleam@dynamic:dynamic_()}.

-spec scan_pages(key_value_storage(BLXS), binary(), gleam@option:option(binary()), list(binary())) -> {ok, list(binary())} | {error, BLXS}.
scan_pages(Storage, Prefix, Cursor, Acc) ->
    gleam@result:'try'((erlang:element(7, Storage))(Prefix, Cursor, 256), fun(_use0) ->
        {Keys, Next} = _use0,
        Acc@1 = gleam@list:fold(Keys, Acc, fun(Acc@2, Key) ->
            [Key | Acc@2]
        end),
        case Next of
            none ->
                {ok, lists:reverse(Acc@1)};

            {some, _} ->
                scan_pages(Storage, Prefix, Next, Acc@1)
        end
    end).

-spec scan_all(key_value_storage(BLXN), binary()) -> {ok, list(binary())} | {error, BLXN}.
-doc(~" Every live key under `prefix`, page by page through `scan`.").
scan_all(Storage, Prefix) ->
    scan_pages(Storage, Prefix, none, []).

-spec next_cursor(list(binary()), integer()) -> gleam@option:option(binary()).
-doc(~" The cursor a backend paging by key order hands back for `page`: the last
 key when the page is full, nothing when it is the final page.").
next_cursor(Page, Limit) ->
    case erlang:length(Page) >= Limit of
        true ->
            _pipe = gleam@list:last(Page),
            gleam@option:from_result(_pipe);

        false ->
            none
    end.

-spec map_error(key_value_storage(BLYB), fun((BLYB) -> BLYD)) -> key_value_storage(BLYD).
-doc(~" The same storage reporting its errors as another type — a `sqlight.Error`
 as the bot's own error, or as a `String` for the subsystems that only log
 them (`telega/jobs`, the dead-letter queue).").
map_error(Storage, F) ->
    {key_value_storage, fun(Key) ->
        _pipe = (erlang:element(2, Storage))(Key),
        gleam@result:map_error(_pipe, F)
    end, fun(Key, Value) ->
        _pipe = (erlang:element(3, Storage))(Key, Value),
        gleam@result:map_error(_pipe, F)
    end, fun(Key, Value, Ttl) ->
        _pipe = (erlang:element(4, Storage))(Key, Value, Ttl),
        gleam@result:map_error(_pipe, F)
    end, fun(Key, Expected, Value, Ttl) ->
        _pipe = (erlang:element(5, Storage))(Key, Expected, Value, Ttl),
        gleam@result:map_error(_pipe, F)
    end, fun(Key) ->
        _pipe = (erlang:element(6, Storage))(Key),
        gleam@result:map_error(_pipe, F)
    end, fun(Prefix, Cursor, Limit) ->
        _pipe = (erlang:element(7, Storage))(Prefix, Cursor, Limit),
        gleam@result:map_error(_pipe, F)
    end}.

-spec report_decode_error(binary(), binary(), binary()) -> nil.
-doc(~" A stored value that will not decode is not the same as a missing one: the
 caller falls back to a default and then persists it *over* the value that
 failed. Say so loudly — a schema change is the usual cause.").
report_decode_error(Kind, Key, Reason) ->
    telega@internal@log:error(<<<<<<<<<<"[storage] failed to decode stored "/utf8, Kind/binary>>/binary, " '"/utf8>>/binary, Key/binary>>/binary, "' — falling back to the default, which will overwrite it: "/utf8>>/binary, Reason/binary>>),
    telega@telemetry:execute([~"telega", ~"storage", ~"decode_error"], [{~"count", 1}], [{~"kind", {string_value, Kind}}, {~"key", {string_value, Key}}]).

-spec session_settings_from_storage(key_value_storage(BLYF), fun((BLYH) -> gleam@json:json()), gleam@dynamic@decode:decoder(BLYH), fun(() -> BLYH)) -> telega@bot:session_settings(BLYH, BLYF).
-doc(~" Derive `SessionSettings` from a `KeyValueStorage`.

 Sessions are stored under the `session:` key namespace as JSON produced by
 `encode`. A decode failure on load is treated as \"no session\" so the bot
 falls back to `default` instead of crashing on a corrupt or migrated value —
 but it is reported first (`telega.storage.decode_error` telemetry plus an
 error log), because the next handler will persist that default over the
 value that failed to decode.").
session_settings_from_storage(Storage, Encode, Decoder, Default) ->
    {session_settings, fun(Key, Session) ->
        Payload = begin
            _pipe = Encode(Session),
            gleam@json:to_string(_pipe)
        end,
        _pipe@1 = (erlang:element(3, Storage))(<<"session:"/utf8, Key/binary>>, Payload),
        gleam@result:map(_pipe@1, fun(_) ->
            Session
        end)
    end, fun(Key) ->
        gleam@result:'try'((erlang:element(2, Storage))(<<"session:"/utf8, Key/binary>>), fun(Maybe) ->
            case Maybe of
                none ->
                    {ok, none};

                {some, Raw} ->
                    case gleam@json:parse(Raw, Decoder) of
                        {ok, Session} ->
                            {ok, {some, Session}};

                        {error, Err} ->
                            report_decode_error(~"session", Key, gleam@string:inspect(Err)),
                            {ok, none}
                    end
            end
        end)
    end, Default}.

-spec envelope_decoder() -> gleam@dynamic@decode:decoder(envelope()).
envelope_decoder() ->
    gleam@dynamic@decode:field(~"v", {decoder, fun gleam@dynamic@decode:decode_int/1}, fun(Version) ->
        gleam@dynamic@decode:field(~"d", {decoder, fun gleam@dynamic@decode:decode_dynamic/1}, fun(Data) ->
            gleam@dynamic@decode:success({envelope, Version, Data})
        end)
    end).

-spec read_versioned(binary(), gleam@dynamic@decode:decoder(BLYU), integer(), fun((integer(), gleam@dynamic:dynamic_()) -> {ok, BLYU} | {error, nil})) -> {ok, BLYU} | {error, binary()}.
read_versioned(Raw, Decoder, Version, Migrate) ->
    gleam@result:'try'(begin
        _pipe = gleam@json:parse(Raw, {decoder, fun gleam@dynamic@decode:decode_dynamic/1}),
        gleam@result:map_error(_pipe, fun(Err) ->
            gleam@string:inspect(Err)
        end)
    end, fun(Value) ->
        {Stored_version, Payload} = case gleam@dynamic@decode:run(Value, envelope_decoder()) of
            {ok, {envelope, Version@1, Data}} ->
                {Version@1, Data};

            {error, _} ->
                {0, Value}
        end,
        case Stored_version =:= Version of
            true ->
                _pipe@1 = gleam@dynamic@decode:run(Payload, Decoder),
                gleam@result:map_error(_pipe@1, fun(Errs) ->
                    gleam@string:inspect(Errs)
                end);

            false ->
                _pipe@2 = Migrate(Stored_version, Payload),
                gleam@result:replace_error(_pipe@2, <<"no migration from schema version "/utf8, (erlang:integer_to_binary(Stored_version))/binary>>)
        end
    end).

-spec session_settings_from_storage_versioned(key_value_storage(BLYL), fun((BLYN) -> gleam@json:json()), gleam@dynamic@decode:decoder(BLYN), fun(() -> BLYN), integer(), fun((integer(), gleam@dynamic:dynamic_()) -> {ok, BLYN} | {error, nil})) -> telega@bot:session_settings(BLYN, BLYL).
-doc(~" Derive `SessionSettings` that carry a schema version.

 The stored value is wrapped in `{\"v\": <version>, \"d\": <encoded session>}`,
 so a build that changes the shape of its session can still read what an
 older build wrote. On load:

 - the envelope's version matches → decode with `decode`;
 - it does not → hand `migrate` the stored version and the raw payload;
 - there is no envelope (the value was written by
   [`session_settings_from_storage`](#session_settings_from_storage)) → the
   version is `0` and `migrate` gets the whole value.

 A `migrate` returning `Error(Nil)` is treated exactly like a value that
 will not decode: reported, then read as \"no session\", so the caller falls
 back to `default`.

 ```gleam
 storage.session_settings_from_storage_versioned(
   storage:,
   encode: encode_session,
   decode: session_decoder(),
   default: fn() { Session(name: \"\", locale: \"en\") },
   version: 2,
   migrate: fn(from, raw) {
     case from {
       // v1 had no `locale`.
       1 -> decode.run(raw, v1_decoder()) |> result.replace_error(Nil)
       _ -> Error(Nil)
     }
   },
 )
 ```").
session_settings_from_storage_versioned(Storage, Encode, Decoder, Default, Version, Migrate) ->
    {session_settings, fun(Key, Session) ->
        Payload = begin
            _pipe = gleam@json:object([{~"v", gleam@json:int(Version)}, {~"d", Encode(Session)}]),
            gleam@json:to_string(_pipe)
        end,
        _pipe@1 = (erlang:element(3, Storage))(<<"session:"/utf8, Key/binary>>, Payload),
        gleam@result:map(_pipe@1, fun(_) ->
            Session
        end)
    end, fun(Key) ->
        gleam@result:'try'((erlang:element(2, Storage))(<<"session:"/utf8, Key/binary>>), fun(Maybe) ->
            case Maybe of
                none ->
                    {ok, none};

                {some, Raw} ->
                    case read_versioned(Raw, Decoder, Version, Migrate) of
                        {ok, Session} ->
                            {ok, {some, Session}};

                        {error, Reason} ->
                            report_decode_error(~"session", Key, Reason),
                            {ok, none}
                    end
            end
        end)
    end, Default}.

-spec do_flow_storage(key_value_storage(BLZG), gleam@option:option(integer())) -> telega@flow@types:flow_storage(BLZG).
do_flow_storage(Storage, Retention_ms) ->
    {flow_storage, fun(Inst) ->
        Key = <<"flow:"/utf8, (erlang:element(2, Inst))/binary>>,
        Payload = telega@flow@instance:to_json_string(Inst),
        case Retention_ms of
            {some, Ttl} ->
                (erlang:element(4, Storage))(Key, Payload, Ttl);

            none ->
                (erlang:element(3, Storage))(Key, Payload)
        end
    end, fun(Id) ->
        gleam@result:'try'((erlang:element(2, Storage))(<<"flow:"/utf8, Id/binary>>), fun(Maybe) ->
            case Maybe of
                none ->
                    {ok, none};

                {some, Raw} ->
                    case telega@flow@instance:from_json_string(Raw) of
                        {ok, Inst} ->
                            {ok, {some, Inst}};

                        {error, Err} ->
                            report_decode_error(~"flow", Id, gleam@string:inspect(Err)),
                            {ok, none}
                    end
            end
        end)
    end, fun(Id) ->
        (erlang:element(6, Storage))(<<"flow:"/utf8, Id/binary>>)
    end, fun(User_id, Chat_id) ->
        gleam@result:'try'(scan_all(Storage, ~"flow:"), fun(Keys) ->
            gleam@list:try_fold(Keys, [], fun(Acc, Key) ->
                gleam@result:'try'((erlang:element(2, Storage))(Key), fun(Maybe) ->
                    case Maybe of
                        none ->
                            {ok, Acc};

                        {some, Raw} ->
                            case telega@flow@instance:from_json_string(Raw) of
                                {ok, Inst} ->
                                    case (erlang:element(4, Inst) =:= User_id) andalso (erlang:element(5, Inst) =:= Chat_id) of
                                        true ->
                                            {ok, [Inst | Acc]};

                                        false ->
                                            {ok, Acc}
                                    end;

                                {error, Err} ->
                                    report_decode_error(~"flow", Key, gleam@string:inspect(Err)),
                                    {ok, Acc}
                            end
                    end
                end)
            end)
        end)
    end}.

-spec flow_storage_from_storage(key_value_storage(BLZA)) -> telega@flow@types:flow_storage(BLZA).
-doc(~" Derive `FlowStorage` from a `KeyValueStorage`.

 Flow instances are stored under the `flow:` key namespace as complete JSON
 (see `instance.to_json`), so subflows and parallel state survive restarts.
 `list_by_user` is served by `scan` over the namespace, replacing the
 secondary index used by the legacy ETS-only implementation.").
flow_storage_from_storage(Storage) ->
    do_flow_storage(Storage, none).

-spec flow_storage_from_storage_with_retention(key_value_storage(BLZD), integer()) -> telega@flow@types:flow_storage(BLZD).
-doc(~" Derive `FlowStorage` that lets the backend reclaim abandoned instances.

 Every save renews the entry, so `retention_ms` is \"how long an instance may
 sit untouched before the backend drops it\". Redis expires it natively; the
 ETS and SQL backends expire lazily on access and skip expired keys in
 `scan`. Without this, a flow a user walked away from stays in storage
 forever — nothing sweeps it.

 Pick a retention comfortably longer than the flow's `builder.with_ttl`:
 once the entry is gone the instance simply looks absent, so `on_timeout`
 will not fire for it and the user's next message starts a fresh flow.").
flow_storage_from_storage_with_retention(Storage, Retention_ms) ->
    do_flow_storage(Storage, {some, Retention_ms}).

-spec dead_letters_from_storage(key_value_storage(any()), gleam@option:option(integer())) -> telega@dead_letter:dead_letters().
-doc(~" Derive a [dead-letter queue](dead_letter.html) from a `KeyValueStorage`.

 Letters live under the `dlq:` prefix, alongside sessions (`session:`) and
 flows (`flow:`), so one backend covers all three. The backend's error type
 is flattened to a `String` — a dead letter is written from the bot actor's
 crash path, where nothing matches on it.

 `retention_ms` bounds how long a letter is kept. `None` keeps letters until
 they are replayed or dropped, which is what you want while debugging and
 not what you want unattended: a bot crashing in a loop writes one entry per
 distinct `update_id`.

 ```gleam
 telega.with_dead_letters(
   builder,
   storage.dead_letters_from_storage(storage, retention_ms: Some(604_800_000)),
 )
 ```").
dead_letters_from_storage(Storage, Retention_ms) ->
    telega@dead_letter:new(fun(Key, Payload) ->
        _pipe = case Retention_ms of
            {some, Ttl} ->
                (erlang:element(4, Storage))(Key, Payload, Ttl);

            none ->
                (erlang:element(3, Storage))(Key, Payload)
        end,
        gleam@result:map_error(_pipe, fun gleam@string:inspect/1)
    end, fun() ->
        _pipe = scan_all(Storage, ~"dlq:"),
        gleam@result:map_error(_pipe, fun gleam@string:inspect/1)
    end, fun(Key) ->
        _pipe = (erlang:element(2, Storage))(Key),
        gleam@result:map_error(_pipe, fun gleam@string:inspect/1)
    end, fun(Key) ->
        _pipe = (erlang:element(6, Storage))(Key),
        gleam@result:map_error(_pipe, fun gleam@string:inspect/1)
    end).

