-module(gleam@erlang@charlist).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([to_string/1, from_string/1]).
-export_type([charlist/0]).
-moduledoc(~" A charlist is a list of integers where all the integers are valid code
 points.

 In practice, you will not come across them often, except perhaps when
 interfacing with Erlang, in particular when using older libraries that do
 not accept binaries as arguments.").

-type charlist() :: any().

-spec to_string(charlist()) -> binary().
-doc(~" Convert a charlist to a string using Erlang's
 `unicode:characters_to_binary`.
").
to_string(A) ->
    unicode:characters_to_binary(A).

-spec from_string(binary()) -> charlist().
-doc(~" Convert a string to a charlist using Erlang's
 `unicode:characters_to_list`.
").
from_string(A) ->
    unicode:characters_to_list(A).

