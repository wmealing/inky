-module(samsung_coap).

%% A small CoAP (RFC 7252) client for talking to a Samsung appliance over
%% its local OCF interface -- plain CoAP on UDP 5683, or CoAP-over-DTLS on
%% 5684. Just enough to send a confirmable GET and read one response; no
%% retransmission, block-wise transfer or observe yet.
%%
%% Right now this backs one thing: diagnose/1, which reads the appliance's
%% unencrypted security resource (/oic/sec/doxm) to find out which
%% credential it wants (a client certificate, or a pre-shared key), so we
%% know whether local control is reachable before building more. CBOR
%% payloads are decoded with erl_cbor.

-export([diagnose/1, resources/1, read/5, get_udp/4, get_dtls/4]).
-export([open/4, close/1, request/2, request/3, encode/1, decode/1]).

%% CoAP: version 1, confirmable, GET.
-define(VERSION, 1).
-define(TYPE_CON, 0).
-define(CODE_GET, 1).

%% Options we use (RFC 7252 table 4; Block2 is RFC 7959).
-define(OPT_URI_PATH, 11).
-define(OPT_ACCEPT, 17).
-define(OPT_BLOCK2, 23).

-define(PAYLOAD_MARKER, 16#FF).

%% application/vnd.ocf+cbor -- the OCF content format.
-define(OCF_CBOR, 10000).

-define(DTLS_PORT, 5684).
-define(UDP_PORT, 5683).

-type request_opts() :: #{path := [binary()],
                          accept => non_neg_integer(),
                          timeout => timeout()}.
-type response() :: #{type := non_neg_integer(),
                      code := {non_neg_integer(), non_neg_integer()},
                      mid := non_neg_integer(),
                      token := binary(),
                      options := [{non_neg_integer(), binary()}],
                      payload := binary()}.
-type conn() :: {dtls, ssl:sslsocket()}
              | {udp, gen_udp:socket(), inet:hostname(), inet:port_number()}.
-export_type([response/0, conn/0]).

%%--------------------------------------------------------------------
%% Diagnostic: which credential does this appliance want?

%% NB: we deliberately send no Accept option. This dryer (and OCF 1.x
%% appliances generally) answers plain CBOR and returns 4.06 Not Acceptable
%% to an Accept of application/vnd.ocf+cbor (?OCF_CBOR, 10000); omitting it,
%% or sending application/cbor (60), both get 2.05 Content.
-spec diagnose(string()) -> binary().
diagnose(Host) ->
    Doxm = #{path => [<<"oic">>, <<"sec">>, <<"doxm">>]},
    Lines =
        [<<"Appliance ", (list_to_binary(Host))/binary, ":">>,
         sec_line("plain UDP 5683", get_udp(Host, ?UDP_PORT, Doxm, 4000)),
         sec_line("DTLS 5684", get_dtls(Host, ?DTLS_PORT, Doxm, 8000)),
         res_line(read(dtls, Host, ?DTLS_PORT, #{path => [<<"oic">>, <<"res">>]}, 8000))],
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

%% The appliance's resource list (/oic/res), reassembled and CBOR-decoded.
%% This is what names the operational resources the status reader will poll.
-spec resources(inet:hostname()) -> {ok, term()} | {error, term()}.
resources(Host) ->
    case read(dtls, Host, ?DTLS_PORT, #{path => [<<"oic">>, <<"res">>]}, 8000) of
        {ok, {2, 5}, Payload} -> decode_cbor(Payload);
        {ok, Code, _} -> {error, {coap, Code}};
        {error, _} = Err -> Err
    end.

%% Interpret a /oic/sec/doxm reading. sct is the bitmask of supported
%% credential types: bit 0 (value 1) is pairwise PSK, bit 3 (value 8) is
%% signing-with-certificate. So bit set => that method is on offer.
sec_line(Where, {ok, #{payload := Payload}}) ->
    case decode_cbor(Payload) of
        {ok, #{<<"sct">> := Sct} = Doxm} ->
            Cert = Sct band 8 =/= 0,
            Psk = Sct band 1 =/= 0,
            iolist_to_binary(
              io_lib:format("  ~s: doxm read ok. sct=~p -> certificate ~s, PSK ~s."
                            " owned=~p, di=~ts, owner=~ts",
                            [Where, Sct, yesno(Cert), yesno(Psk),
                             maps:get(<<"owned">>, Doxm, undefined),
                             fmt(maps:get(<<"deviceuuid">>, Doxm, undefined)),
                             fmt(maps:get(<<"devowneruuid">>, Doxm, undefined))]));
        {ok, Other} ->
            iolist_to_binary(io_lib:format("  ~s: doxm read ok but no sct field: ~0p", [Where, Other]));
        {error, Why} ->
            iolist_to_binary(io_lib:format("  ~s: response wasn't CBOR (~0p); raw ~0p",
                                           [Where, Why, Payload]))
    end;
sec_line(Where, {error, Reason}) ->
    iolist_to_binary(io_lib:format("  ~s: no doxm (~0p)", [Where, Reason])).

res_line({ok, {2, 5}, Payload}) ->
    case decode_cbor(Payload) of
        {ok, Decoded} ->
            N = if is_list(Decoded) -> length(Decoded); true -> 1 end,
            iolist_to_binary(io_lib:format("  DTLS /oic/res ok: ~p bytes, ~p resource(s)",
                                           [byte_size(Payload), N]));
        {error, Why} ->
            iolist_to_binary(io_lib:format("  DTLS /oic/res ok, ~p bytes but not CBOR (~0p)",
                                           [byte_size(Payload), Why]))
    end;
res_line({ok, Code, _}) ->
    iolist_to_binary(io_lib:format("  DTLS /oic/res: CoAP ~p", [Code]));
res_line({error, Reason}) ->
    iolist_to_binary(io_lib:format("  DTLS /oic/res: ~0p", [Reason])).

yesno(true) -> "offered";
yesno(false) -> "no".

fmt(undefined) -> "-";
fmt(B) when is_binary(B) -> B;
fmt(Other) -> io_lib:format("~0p", [Other]).

%%--------------------------------------------------------------------
%% Connections. A connection is held open so a block-wise read (several
%% request/response round-trips) reuses one socket -- for DTLS that matters,
%% the handshake being the expensive part.

-spec open(dtls | udp, inet:hostname(), inet:port_number(), timeout()) ->
          {ok, conn()} | {error, term()}.
open(dtls, Host, Port, Timeout) ->
    ConnOpts = [{protocol, dtls}, {verify, verify_none}, binary, {active, false}],
    case ssl:connect(Host, Port, ConnOpts, Timeout) of
        {ok, Socket} -> {ok, {dtls, Socket}};
        {error, Reason} -> {error, {dtls_connect, Reason}}
    end;
open(udp, Host, Port, _Timeout) ->
    case gen_udp:open(0, [binary, {active, false}]) of
        {ok, Socket} -> {ok, {udp, Socket, Host, Port}};
        {error, Reason} -> {error, Reason}
    end.

-spec close(conn()) -> ok.
close({dtls, Socket}) -> ssl:close(Socket);
close({udp, Socket, _, _}) -> gen_udp:close(Socket).

%% Send one message, wait for one datagram, decode it.
-spec exchange(conn(), binary(), timeout()) -> {ok, response()} | {error, term()}.
exchange({dtls, Socket}, Packet, Timeout) ->
    case ssl:send(Socket, Packet) of
        ok ->
            case ssl:recv(Socket, 0, Timeout) of
                {ok, Reply} -> {ok, decode(iolist_to_binary([Reply]))};
                {error, Reason} -> {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end;
exchange({udp, Socket, Host, Port}, Packet, Timeout) ->
    case gen_udp:send(Socket, Host, Port, Packet) of
        ok ->
            case gen_udp:recv(Socket, 0, Timeout) of
                {ok, {_Addr, _Port, Reply}} -> {ok, decode(Reply)};
                {error, Reason} -> {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%%--------------------------------------------------------------------
%% Reads. get/4 is a single round-trip (what diagnose uses); read/3
%% follows Block2 transfer and returns the whole resource.

-spec get_udp(inet:hostname(), inet:port_number(), request_opts(), timeout()) ->
          {ok, response()} | {error, term()}.
get_udp(Host, Port, Opts, Timeout) ->
    with_conn(udp, Host, Port, Timeout,
              fun(C) -> exchange(C, request(?CODE_GET, Opts), Timeout) end).

-spec get_dtls(inet:hostname(), inet:port_number(), request_opts(), timeout()) ->
          {ok, response()} | {error, term()}.
get_dtls(Host, Port, Opts, Timeout) ->
    with_conn(dtls, Host, Port, Timeout,
              fun(C) -> exchange(C, request(?CODE_GET, Opts), Timeout) end).

%% GET a resource whole, following Block2 (RFC 7959) when the appliance
%% splits a large payload (e.g. /oic/res) across blocks. Returns the
%% response code of the first block and the reassembled payload.
-spec read(dtls | udp, inet:hostname(), inet:port_number(), request_opts(), timeout()) ->
          {ok, {non_neg_integer(), non_neg_integer()}, binary()} | {error, term()}.
read(Transport, Host, Port, Opts, Timeout) ->
    read(Transport, Host, Port, Opts, Timeout, 3).

%% The appliance often drops the first datagram when it has been idle, so
%% a timed-out read is retried on a fresh connection a few times before
%% giving up.
read(_Transport, _Host, _Port, _Opts, _Timeout, 0) ->
    {error, timeout};
read(Transport, Host, Port, Opts, Timeout, Tries) ->
    case with_conn(Transport, Host, Port, Timeout,
                   fun(C) -> read_blocks(C, Opts, Timeout) end) of
        {error, timeout} -> read(Transport, Host, Port, Opts, Timeout, Tries - 1);
        Other -> Other
    end.

with_conn(Transport, Host, Port, Timeout, Fun) ->
    case open(Transport, Host, Port, Timeout) of
        {ok, Conn} ->
            try Fun(Conn) after close(Conn) end;
        {error, _} = Err ->
            Err
    end.

%% Stop runaway transfers: 64 x 1 KB is far more than any appliance resource.
-define(MAX_BLOCKS, 64).

%% All blocks of one transfer must carry the SAME token: this appliance
%% (IoTivity) correlates the continuation by token and silently drops a
%% block request with a fresh one. So the token is fixed for the sequence.
read_blocks(Conn, Opts, Timeout) ->
    Token = crypto:strong_rand_bytes(4),
    read_blocks(Conn, Opts, Timeout, Token, 0, undefined, <<>>).

read_blocks(_Conn, _Opts, _Timeout, _Token, Num, _Szx, _Acc) when Num >= ?MAX_BLOCKS ->
    {error, too_many_blocks};
read_blocks(Conn, Opts, Timeout, Token, Num, Szx, Acc) ->
    Extra = block2_request_option(Num, Szx),
    Packet = request(?CODE_GET, Opts#{token => Token}, Extra),
    case exchange(Conn, Packet, Timeout) of
        {ok, #{code := Code, payload := Part, options := RespOpts}} ->
            Acc1 = <<Acc/binary, Part/binary>>,
            case block2(RespOpts) of
                %% No Block2, or the server says this was the last block.
                none -> {ok, Code, Acc1};
                {_RNum, 0, _RSzx} -> {ok, Code, Acc1};
                {RNum, 1, RSzx} ->
                    read_blocks(Conn, Opts, Timeout, Token, RNum + 1, RSzx, Acc1)
            end;
        {error, _} = Err ->
            Err
    end.

%% The Block2 option to ask for block Num. Nothing for the first request
%% (let the server choose the size); the server's SZX thereafter.
block2_request_option(0, _Szx) ->
    [];
block2_request_option(Num, Szx) ->
    [{?OPT_BLOCK2, uint((Num bsl 4) bor Szx)}].

%% {Num, More, Szx} from a response's Block2 option, or none. The value is
%% NUM (variable) | M (1 bit) | SZX (3 bits), as a CoAP uint.
block2(Options) ->
    case lists:keyfind(?OPT_BLOCK2, 1, Options) of
        {?OPT_BLOCK2, Bin} ->
            V = binary:decode_unsigned(Bin),
            {V bsr 4, (V bsr 3) band 1, V band 7};
        false ->
            none
    end.

%%--------------------------------------------------------------------
%% Message encode / decode.

%% A GET built from request_opts(): its Uri-Path and optional Accept.
-spec request(non_neg_integer(), request_opts()) -> binary().
request(Code, Opts) ->
    request(Code, Opts, []).

%% As request/2, plus any extra {OptNum, Value} options (Block2 for a
%% block-wise read). encode/1 keysorts them into the right order.
-spec request(non_neg_integer(), request_opts(), [{non_neg_integer(), binary()}]) -> binary().
request(Code, Opts, Extra) ->
    Path = maps:get(path, Opts),
    PathOpts = [{?OPT_URI_PATH, Seg} || Seg <- Path],
    AcceptOpts = case maps:get(accept, Opts, undefined) of
                     undefined -> [];
                     N -> [{?OPT_ACCEPT, uint(N)}]
                 end,
    Token = maps:get(token, Opts, crypto:strong_rand_bytes(4)),
    encode(#{type => ?TYPE_CON, code => Code, mid => rand:uniform(65536) - 1,
             token => Token,
             options => PathOpts ++ AcceptOpts ++ Extra, payload => <<>>}).

-spec encode(map()) -> binary().
encode(#{type := Type, code := Code, mid := Mid} = Msg) ->
    Token = maps:get(token, Msg, <<>>),
    Options = lists:keysort(1, maps:get(options, Msg, [])),
    Payload = maps:get(payload, Msg, <<>>),
    Tkl = byte_size(Token),
    Head = <<?VERSION:2, Type:2, Tkl:4, Code:8, Mid:16, Token/binary>>,
    OptBin = encode_options(Options, 0, <<>>),
    PayBin = case Payload of
                 <<>> -> <<>>;
                 _ -> <<?PAYLOAD_MARKER, Payload/binary>>
             end,
    <<Head/binary, OptBin/binary, PayBin/binary>>.

encode_options([], _Last, Acc) ->
    Acc;
encode_options([{Num, Value} | Rest], Last, Acc) ->
    Delta = Num - Last,
    Len = byte_size(Value),
    {DeltaNib, DeltaExt} = ext(Delta),
    {LenNib, LenExt} = ext(Len),
    Opt = <<DeltaNib:4, LenNib:4, DeltaExt/binary, LenExt/binary, Value/binary>>,
    encode_options(Rest, Num, <<Acc/binary, Opt/binary>>).

%% CoAP's 4-bit field with its 0/8/16-bit extension (RFC 7252 3.1).
ext(V) when V < 13 -> {V, <<>>};
ext(V) when V < 269 -> {13, <<(V - 13):8>>};
ext(V) -> {14, <<(V - 269):16>>}.

-spec decode(binary()) -> response().
decode(<<?VERSION:2, Type:2, Tkl:4, Class:3, Detail:5, Mid:16, Rest0/binary>>) ->
    <<Token:Tkl/binary, Rest1/binary>> = Rest0,
    {Options, Payload} = decode_options(Rest1, 0, []),
    #{type => Type, code => {Class, Detail}, mid => Mid,
      token => Token, options => Options, payload => Payload}.

decode_options(<<?PAYLOAD_MARKER, Payload/binary>>, _Last, Acc) ->
    {lists:reverse(Acc), Payload};
decode_options(<<>>, _Last, Acc) ->
    {lists:reverse(Acc), <<>>};
decode_options(<<DeltaNib:4, LenNib:4, Rest0/binary>>, Last, Acc) ->
    {Delta, Rest1} = unext(DeltaNib, Rest0),
    {Len, Rest2} = unext(LenNib, Rest1),
    <<Value:Len/binary, Rest3/binary>> = Rest2,
    Num = Last + Delta,
    decode_options(Rest3, Num, [{Num, Value} | Acc]).

unext(13, <<E:8, Rest/binary>>) -> {E + 13, Rest};
unext(14, <<E:16, Rest/binary>>) -> {E + 269, Rest};
unext(N, Rest) when N < 13 -> {N, Rest}.

%% A CoAP option uint is a minimal-length big-endian integer (RFC 7252 3.2).
uint(0) -> <<>>;
uint(N) when N =< 16#FF -> <<N:8>>;
uint(N) when N =< 16#FFFF -> <<N:16>>;
uint(N) when N =< 16#FFFFFF -> <<N:24>>;
uint(N) -> <<N:32>>.

decode_cbor(Bin) ->
    case erl_cbor:decode(Bin) of
        {ok, Value, _Rest} -> {ok, Value};
        {error, _} = Err -> Err
    end.
