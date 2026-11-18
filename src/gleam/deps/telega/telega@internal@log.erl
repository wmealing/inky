-module(telega@internal@log).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([error_d/2, error/1, info_d/2, info/1, warning/1, with_metadata/2]).
-moduledoc(false).

-spec error_d(binary(), any()) -> nil.
-doc(false).
error_d(Prefix, Message) ->
    logging:log(error, <<<<Prefix/binary, ": "/utf8>>/binary, (gleam@string:inspect(Message))/binary>>).

-spec error(binary()) -> nil.
-doc(false).
error(Message) ->
    logging:log(error, Message).

-spec info_d(binary(), any()) -> nil.
-doc(false).
info_d(Prefix, Message) ->
    logging:log(info, <<<<Prefix/binary, ": "/utf8>>/binary, (gleam@string:inspect(Message))/binary>>).

-spec info(binary()) -> nil.
-doc(false).
info(Message) ->
    logging:log(info, Message).

-spec warning(binary()) -> nil.
-doc(false).
warning(Message) ->
    logging:log(warning, Message).

-spec to_metadata(list({binary(), binary()})) -> gleam@dict:dict(gleam@erlang@atom:atom_(), gleam@dynamic:dynamic_()).
-doc(false).
to_metadata(Fields) ->
    _pipe = Fields,
    _pipe@1 = gleam@list:map(_pipe, fun(Field) ->
        {erlang:binary_to_atom(erlang:element(1, Field)), gleam_stdlib:identity(erlang:element(2, Field))}
    end),
    maps:from_list(_pipe@1).

-spec with_metadata(list({binary(), binary()}), fun(() -> FAP)) -> FAP.
-doc(false).
with_metadata(Fields, Run) ->
    Previous = logger:get_process_metadata(),
    _ = logger:update_process_metadata(to_metadata(Fields)),
    Result = Run(),
    Had_metadata = begin
        _pipe = gleam@dynamic@decode:run(Previous, gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_dynamic/1}, {decoder, fun gleam@dynamic@decode:decode_dynamic/1})),
        gleam@result:is_ok(_pipe)
    end,
    _ = case Had_metadata of
        true ->
            logger:set_process_metadata(Previous);

        false ->
            logger:unset_process_metadata()
    end,
    Result.

