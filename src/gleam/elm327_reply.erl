-module(elm327_reply).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse/1]).
-export_type([reply_error/0, message/0]).
-moduledoc(~" What an ELM327 says back to an OBD request, read into #{Header => Payload}:
 one entry per ECU that answered (7E8 the engine, 7EA the hybrid
 system...), CAN frames reassembled (ISO 15765-2 single, first and
 consecutive frames) and the padding dropped. Headers on (ATH1) so replies
 can be told apart, 11-bit (7E8) or 29-bit (18DAF110). elm327 does the
 talking; this only reads, and obd decodes what it hands back.

 Written in Gleam, compiled to src/gleam/elm327_reply.erl. From Erlang,
 parse/1 returns {ok, #{Header => Payload}} or {error, Why}, Why one of
 no_data, unable_to_connect, can_error, bus_error, buffer_full, stopped,
 unknown_command or {unparsed, Line}.").

-type reply_error() :: unknown_command | no_data | unable_to_connect | can_error | bus_error | buffer_full | stopped | {unparsed, binary()}.

-type message() :: {message, integer(), bitstring()}.

-spec add_frame(gleam@dict:dict(binary(), message()), binary(), bitstring()) -> gleam@dict:dict(binary(), message()).
-doc(~" The frame's top four bits say which kind: 0 single (a 4-bit length), 1
 first (a 12-bit length), 2 consecutive (a sequence number), appended to
 that header's first frame. Anything else, or a consecutive frame with no
 first, is ignored.").
add_frame(Acc, Header, Frame) ->
    case Frame of
        <<0:4, Length:4, Data/binary>> ->
            gleam@dict:insert(Acc, Header, {message, Length, Data});

        <<1:4, Length@1:12, Data@1/binary>> ->
            gleam@dict:insert(Acc, Header, {message, Length@1, Data@1});

        <<2:4, _:4, Data@2/binary>> ->
            case gleam_stdlib:map_get(Acc, Header) of
                {ok, M} ->
                    gleam@dict:insert(Acc, Header, {message, erlang:element(2, M), gleam@bit_array:append(erlang:element(3, M), Data@2)});

                {error, nil} ->
                    Acc
            end;

        _ ->
            Acc
    end.

-spec header_and_frame(binary()) -> {ok, {binary(), bitstring()}} | {error, nil}.
-doc(~" Split by bytes, not graphemes: the header is the first 3 or 8 bytes.").
header_and_frame(Line) ->
    Hex = begin
        _pipe = Line,
        _pipe@1 = gleam@string:trim(_pipe),
        _pipe@2 = gleam@string:replace(_pipe@1, ~" ", ~""),
        gleam_stdlib:identity(_pipe@2)
    end,
    Size = erlang:byte_size(Hex),
    Header_size = case Size rem 2 of
        1 ->
            3;

        _ ->
            8
    end,
    gleam@bool:guard(Size =< Header_size, {error, nil}, fun() ->
        gleam@result:'try'(begin
            _pipe@3 = gleam_stdlib:bit_array_slice(Hex, 0, Header_size),
            gleam@result:'try'(_pipe@3, fun gleam@bit_array:to_string/1)
        end, fun(Header) ->
            gleam@result:'try'(begin
                _pipe@4 = gleam_stdlib:bit_array_slice(Hex, Header_size, Size - Header_size),
                gleam@result:'try'(_pipe@4, fun gleam@bit_array:to_string/1)
            end, fun(Digits) ->
                gleam@result:map(gleam_stdlib:base16_decode(Digits), fun(Frame) ->
                    {Header, Frame}
                end)
            end)
        end)
    end).

-spec frames(list(binary()), gleam@dict:dict(binary(), message())) -> {ok, gleam@dict:dict(binary(), bitstring())} | {error, reply_error()}.
-doc(~" Each line is a header and a CAN frame. An odd number of hex digits means
 an 11-bit header (three digits), even a 29-bit one (eight).").
frames(Lines, Acc) ->
    case Lines of
        [] ->
            {ok, gleam@dict:map_values(Acc, fun(_, M) ->
                _pipe = gleam_stdlib:bit_array_slice(erlang:element(3, M), 0, gleam@int:min(erlang:element(2, M), erlang:byte_size(erlang:element(3, M)))),
                gleam@result:unwrap(_pipe, erlang:element(3, M))
            end)};

        [Line | Rest] ->
            case header_and_frame(Line) of
                {ok, {Header, Frame}} ->
                    frames(Rest, add_frame(Acc, Header, Frame));

                {error, nil} ->
                    {error, {unparsed, Line}}
            end
    end.

-spec reply_error(binary()) -> {ok, reply_error()} | {error, nil}.
reply_error(Line) ->
    case gleam@string:trim(Line) of
        ~"?" ->
            {ok, unknown_command};

        Text ->
            gleam@list:find_map([{~"NO DATA", no_data}, {~"UNABLE TO CONNECT", unable_to_connect}, {~"CAN ERROR", can_error}, {~"BUS ERROR", bus_error}, {~"BUFFER FULL", buffer_full}, {~"STOPPED", stopped}], fun(E) ->
                case gleam_stdlib:contains_string(Text, erlang:element(1, E)) of
                    true ->
                        {ok, erlang:element(2, E)};

                    false ->
                        {error, nil}
                end
            end)
    end.

-spec parse(binary()) -> {ok, gleam@dict:dict(binary(), bitstring())} | {error, reply_error()}.
parse(Reply) ->
    Lines = begin
        _pipe = gleam@string:replace(Reply, ~"\r\n", ~"\n"),
        _pipe@1 = gleam@string:split(_pipe, ~"\r"),
        _pipe@2 = gleam@list:flat_map(_pipe@1, fun(_capture) ->
            gleam@string:split(_capture, ~"\n")
        end),
        gleam@list:filter(_pipe@2, fun(Line) ->
            (Line /= ~"") andalso not gleam@list:contains([~"SEARCHING...", ~"BUS INIT...", ~"OK"], gleam@string:trim(Line))
        end)
    end,
    case gleam@list:find_map(Lines, fun reply_error/1) of
        {ok, Error} ->
            {error, Error};

        {error, nil} ->
            frames(Lines, maps:new())
    end.

