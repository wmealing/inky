-module(telega@internal@scope).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([unique_integer/0, put/2, get/1, erase/1, entries/0, restore/1]).
-moduledoc(false).

-spec unique_integer() -> integer().
-doc(false).
unique_integer() ->
    erlang:unique_integer().

-spec put(binary(), any()) -> gleam@dynamic:dynamic_().
-doc(false).
put(Key, Value) ->
    erlang:put(Key, Value).

-spec get(binary()) -> gleam@dynamic:dynamic_().
-doc(false).
get(Key) ->
    erlang:get(Key).

-spec erase(binary()) -> gleam@dynamic:dynamic_().
-doc(false).
erase(Key) ->
    erlang:erase(Key).

-spec entries() -> list({binary(), gleam@dynamic:dynamic_()}).
-doc(false).
entries() ->
    telega_process_ffi:scope_entries().

-spec restore(list({binary(), gleam@dynamic:dynamic_()})) -> nil.
-doc(false).
restore(Entries) ->
    telega_process_ffi:restore_scope_entries(Entries).

