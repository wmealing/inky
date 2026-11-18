-module(telega@internal@rate_limiter).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/2, hit/2]).
-export_type([ets_table/0, rate_limiter/0]).
-moduledoc(false).

-type ets_table() :: any().

-opaque rate_limiter() :: {rate_limiter, ets_table(), integer(), integer()}.

-spec new(integer(), integer()) -> rate_limiter().
-doc(false).
new(Limit, Window_ms) ->
    Table = ets:new(erlang:binary_to_atom(~"telega_rate_limiter"), [erlang:binary_to_atom(~"set"), erlang:binary_to_atom(~"public")]),
    {rate_limiter, Table, Limit, Window_ms}.

-spec hit(rate_limiter(), binary()) -> boolean().
-doc(false).
hit(Limiter, Key) ->
    {rate_limiter, Table, Limit, Window_ms} = Limiter,
    Now = telega@internal@utils:current_time_ms(),
    case ets:lookup(Table, Key) of
        [{_, Count, Window_started_at} | _] when (Now - Window_started_at) < Window_ms ->
            case Count < Limit of
                true ->
                    ets:insert(Table, {Key, Count + 1, Window_started_at}),
                    true;

                false ->
                    false
            end;

        _ ->
            ets:insert(Table, {Key, 1, Now}),
            true
    end.

