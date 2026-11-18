-module(telega@flow@storage).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([generate_id/3, create_ets_storage/0, create_noop_storage/0]).
-moduledoc(~" Storage utilities for flow persistence.

 `FlowStorage` is now derived from the unified `telega/storage`
 `KeyValueStorage` contract. The ETS implementation lives in
 `telega/storage/ets`; this module wires it into the flow contract.").

-spec generate_id(integer(), integer(), binary()) -> binary().
-doc(~" Generate a flow instance ID from user, chat, and flow name").
generate_id(User_id, Chat_id, Flow_name) ->
    <<<<<<<<Flow_name/binary, "_"/utf8>>/binary, (erlang:integer_to_binary(Chat_id))/binary>>/binary, "_"/utf8>>/binary, (erlang:integer_to_binary(User_id))/binary>>.

-spec create_ets_storage() -> {ok, telega@flow@types:flow_storage(any())} | {error, telega@error:telega_error()}.
-doc(~" Create ETS-backed storage for flow instances.

 Data persists in memory for the lifetime of the VM but does NOT survive VM
 restarts. For persistence across restarts, build a `FlowStorage` from a
 database-backed `KeyValueStorage` via `storage.flow_storage_from_storage`.").
create_ets_storage() ->
    gleam@result:'try'(telega@storage@ets:new(~"telega_flow_storage"), fun(Kv) ->
        {ok, telega@storage:flow_storage_from_storage(Kv)}
    end).

-spec create_noop_storage() -> telega@flow@types:flow_storage(any()).
-doc(~" Create no-op storage that discards all data.
 Useful for testing or stateless flows that don't need persistence.").
create_noop_storage() ->
    {flow_storage, fun(_) ->
        {ok, nil}
    end, fun(_) ->
        {ok, none}
    end, fun(_) ->
        {ok, nil}
    end, fun(_, _) ->
        {ok, []}
    end}.

