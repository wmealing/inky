-module(telega@internal@multipart).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new_boundary/0, content_type_header/1, encode/2]).
-export_type([part/0]).
-moduledoc(false).

-type part() :: {field_part, binary(), binary()} | {file_part, binary(), binary(), binary(), bitstring()}.

-spec new_boundary() -> binary().
-doc(false).
new_boundary() ->
    <<"----telegaFormBoundary"/utf8, (telega@internal@utils:random_string(24))/binary>>.

-spec content_type_header(binary()) -> binary().
-doc(false).
content_type_header(Boundary) ->
    <<"multipart/form-data; boundary="/utf8, Boundary/binary>>.

-spec str(binary()) -> bitstring().
-doc(false).
str(Value) ->
    gleam_stdlib:identity(Value).

-spec header_safe(binary()) -> binary().
-doc(false).
header_safe(Value) ->
    _pipe = Value,
    _pipe@1 = gleam@string:to_graphemes(_pipe),
    _pipe@2 = gleam@list:filter_map(_pipe@1, fun(Grapheme) ->
        case Grapheme of
            ~"\"" ->
                {ok, ~"'"};

            ~"\r" ->
                {error, nil};

            ~"\n" ->
                {error, nil};

            ~"\r\n" ->
                {error, nil};

            _ ->
                {ok, Grapheme}
        end
    end),
    erlang:list_to_binary(_pipe@2).

-spec encode_part(binary(), part()) -> bitstring().
-doc(false).
encode_part(Boundary, Part) ->
    case Part of
        {field_part, Name, Value} ->
            gleam_stdlib:bit_array_concat([str(<<<<"--"/utf8, Boundary/binary>>/binary, "\r\n"/utf8>>), str(<<<<"Content-Disposition: form-data; name=\""/utf8, (header_safe(Name))/binary>>/binary, "\"\r\n\r\n"/utf8>>), str(Value), str(~"\r\n")]);

        {file_part, Name@1, Filename, Content_type, Content} ->
            gleam_stdlib:bit_array_concat([str(<<<<"--"/utf8, Boundary/binary>>/binary, "\r\n"/utf8>>), str(<<<<<<<<"Content-Disposition: form-data; name=\""/utf8, (header_safe(Name@1))/binary>>/binary, "\"; filename=\""/utf8>>/binary, (header_safe(Filename))/binary>>/binary, "\"\r\n"/utf8>>), str(<<<<"Content-Type: "/utf8, (header_safe(Content_type))/binary>>/binary, "\r\n\r\n"/utf8>>), Content, str(~"\r\n")])
    end.

-spec encode(binary(), list(part())) -> bitstring().
-doc(false).
encode(Boundary, Parts) ->
    Body = begin
        _pipe = Parts,
        _pipe@1 = gleam@list:map(_pipe, fun(_capture) ->
            encode_part(Boundary, _capture)
        end),
        gleam_stdlib:bit_array_concat(_pipe@1)
    end,
    gleam_stdlib:bit_array_concat([Body, str(<<<<"--"/utf8, Boundary/binary>>/binary, "--\r\n"/utf8>>)]).

