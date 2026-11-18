-module(telega@internal@ets_table).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([create_owned/0]).
-export_type([ets_table/0]).
-moduledoc(false).

-type ets_table() :: any().

-spec hold(ets_table()) -> nil.
-doc(false).
hold(Table) ->
    gleam_erlang_ffi:sleep(60000),
    case telega_ets_ffi:is_alive(Table) of
        true ->
            hold(Table);

        false ->
            nil
    end.

-spec create_owned() -> ets_table().
-doc(false).
create_owned() ->
    Ready = gleam@erlang@process:new_subject(),
    proc_lib:spawn(fun() ->
        Table = ets:new(erlang:binary_to_atom(~"telega_owned_table"), [erlang:binary_to_atom(~"set"), erlang:binary_to_atom(~"public")]),
        gleam@erlang@process:send(Ready, Table),
        hold(Table)
    end),
    case gleam@erlang@process:'receive'(Ready, 5000) of
        {ok, Table} ->
            Table;

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"ETS table owner failed to start",
                file => ~"src/telega/internal/ets_table.gleam",
                module => ~"telega/internal/ets_table",
                function => ~"create_owned",
                line => 34,
                value => _value,
                start => 1065,
                'end' => 1116,
                pattern_start => 1076,
                pattern_end => 1085
            })
    end.

