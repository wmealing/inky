-module(telega@internal@coerce).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([unsafe_coerce/1]).
-moduledoc(false).

-spec unsafe_coerce(any()) -> any().
-doc(false).
unsafe_coerce(Value) ->
    _pipe = Value,
    _pipe@1 = erlang:term_to_binary(_pipe),
    erlang:binary_to_term(_pipe@1).

