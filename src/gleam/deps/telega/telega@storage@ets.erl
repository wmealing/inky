-module(telega@storage@ets).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1]).
-export_type([ets_table/0]).
-moduledoc(~" ETS-backed `KeyValueStorage` with lazy TTL expiration.

 Values live in a public, named ETS table for the lifetime of the VM but do
 NOT survive a VM restart. TTL is enforced lazily: an expired entry is only
 removed when it is next accessed via `get` or `scan`. For persistence
 across restarts use a database-backed package (Postgres/SQLite/Redis).").

-type ets_table() :: any().

-spec is_after(binary(), gleam@option:option(binary())) -> boolean().
is_after(Key, Cursor) ->
    case Cursor of
        none ->
            true;

        {some, Cursor@1} ->
            gleam@string:compare(Key, Cursor@1) =:= gt
    end.

-spec is_live(integer()) -> boolean().
-doc(~" An `expires_at` of `0` means \"never expires\".").
is_live(Expires_at) ->
    (Expires_at =:= 0) orelse (telega@internal@utils:current_time_ms() < Expires_at).

-spec do_scan(ets_table(), binary(), gleam@option:option(binary()), integer()) -> list(binary()).
-doc(~" The live keys under `prefix` in key order, `limit` of them past `after`.
 A `set` table has no order, so every page is a pass over the table —
 fine for the in-memory sizes ETS holds.").
do_scan(Table, Prefix, After, Limit) ->
    _pipe = ets:tab2list(Table),
    _pipe@1 = gleam@list:filter_map(_pipe, fun(Entry) ->
        {Key, _, Expires_at} = Entry,
        case (gleam_stdlib:string_starts_with(Key, Prefix) andalso is_live(Expires_at)) andalso is_after(Key, After) of
            true ->
                {ok, Key};

            false ->
                {error, nil}
        end
    end),
    _pipe@2 = gleam@list:sort(_pipe@1, fun gleam@string:compare/2),
    gleam@list:take(_pipe@2, Limit).

-spec do_get(ets_table(), binary()) -> gleam@option:option(binary()).
do_get(Table, Key) ->
    case ets:lookup(Table, Key) of
        [] ->
            none;

        [{_, Value, Expires_at} | _] ->
            case is_live(Expires_at) of
                true ->
                    {some, Value};

                false ->
                    ets:delete(Table, Key),
                    none
            end
    end.

-spec is_undefined(gleam@dynamic:dynamic_()) -> boolean().
is_undefined(Value) ->
    case gleam_erlang_ffi:atom_from_string(~"undefined") of
        {ok, Undefined} ->
            Value =:= gleam_erlang_ffi:identity(Undefined);

        {error, _} ->
            false
    end.

-spec start_table(gleam@erlang@atom:atom_()) -> ets_table().
start_table(Name) ->
    case is_undefined(ets:whereis(Name)) of
        true ->
            ets:new(Name, [erlang:binary_to_atom(~"set"), erlang:binary_to_atom(~"public"), erlang:binary_to_atom(~"named_table")]);

        false ->
            gleam_stdlib:identity(ets:whereis(Name))
    end.

-spec new(binary()) -> {ok, telega@storage:key_value_storage(any())} | {error, telega@error:telega_error()}.
-doc(~" Create an ETS-backed `KeyValueStorage`.

 `name` is the ETS table name; reusing the same name returns a handle to the
 existing table. The error type stays generic because none of the operations
 can fail, so the result composes with flows/sessions of any error type.").
new(Name) ->
    Table = start_table(erlang:binary_to_atom(Name)),
    {ok, {key_value_storage, fun(Key) ->
        {ok, do_get(Table, Key)}
    end, fun(Key, Value) ->
        ets:insert(Table, {Key, Value, 0}),
        {ok, nil}
    end, fun(Key, Value, Ttl_ms) ->
        ets:insert(Table, {Key, Value, telega@internal@utils:current_time_ms() + Ttl_ms}),
        {ok, nil}
    end, fun(Key, Expected, Value, Ttl_ms) ->
        Now = telega@internal@utils:current_time_ms(),
        Expires_at = case Ttl_ms of
            none ->
                0;

            {some, Ms} ->
                Now + Ms
        end,
        {ok, telega_ets_ffi:compare_and_set(Table, Key, Expected, Value, Expires_at, Now)}
    end, fun(Key) ->
        ets:delete(Table, Key),
        {ok, nil}
    end, fun(Prefix, Cursor, Limit) ->
        Page = do_scan(Table, Prefix, Cursor, Limit),
        {ok, {Page, telega@storage:next_cursor(Page, Limit)}}
    end}}.

