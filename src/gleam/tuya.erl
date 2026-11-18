-module(tuya).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse_version/1, decode/3, dps/1, encode/5, session_key/4, 'query'/1, set/2]).
-export_type([version/0, device/0, error/0, frame/0, request/0, socket/0]).
-moduledoc(~" A Tuya device's local protocol (TCP 6668), which Arlec Grid Connect gear
 and most cheap Wi-Fi plugs and bulbs speak underneath. Talks to one device
 by its id and local key, both from Tuya's cloud (sys.config.example says
 how): the key can't be had from the network.

 Three versions, each framed and encrypted differently:
   3.3  55AA frames, CRC32, AES-128-ECB under the local key;
   3.4  55AA frames, HMAC-SHA256, AES-128-ECB under a session key agreed
        first (nonces swapped under the local key);
   3.5  6699 frames, AES-128-GCM under a session key agreed the same way.
 A device answers only its own version and drops anything else, so with no
 version given each is tried, newest first, and the one that worked is
 remembered (persistent_term) for next time.

 A device's state is its data points (dps), a map from number (\"20\") to
 value. query/1 reads them, set/2 writes some. One connection per request:
 connect, agree a key, ask, close. The devices take few connections at
 once, so requests to one host wait their turn.

 Written in Gleam, compiled to src/gleam/tuya.erl; the crypto and the
 socket are tuya_ffi.erl. From Erlang a device is
 {device, Host, Port, Id, Key, Version}, Version {some, v33 | v34 | v35}
 or none; query/1 and set/2 return {ok, #{Dp => Value}} or {error, Why}.").

-type version() :: v33 | v34 | v35.

-type device() :: {device, binary(), integer(), binary(), bitstring(), gleam@option:option(version())}.

-type error() :: {connect, binary()} | timed_out | {socket, binary()} | busy | bad_key_length | no_version_answered | wrong_key | bad_handshake | bad_checksum | short_frame | bad_frame | bad_cipher.

-type frame() :: {frame, integer(), integer(), integer(), bitstring()}.

-type request() :: 'query' | {set, list({binary(), gleam@json:json()})}.

-type socket() :: any().

-spec parse_version(binary()) -> gleam@option:option(version()).
-doc(~" A version as configured (\"3.5\").").
parse_version(Text) ->
    case Text of
        ~"3.3" ->
            {some, v33};

        ~"3.4" ->
            {some, v34};

        ~"3.5" ->
            {some, v35};

        _ ->
            none
    end.

-spec deadline() -> integer().
deadline() ->
    tuya_ffi:monotonic_ms() + 3000.

-spec version_text(version()) -> bitstring().
version_text(V) ->
    case V of
        v33 ->
            <<"3.3"/utf8>>;

        v34 ->
            <<"3.4"/utf8>>;

        v35 ->
            <<"3.5"/utf8>>
    end.

-spec strip_header(version(), bitstring()) -> bitstring().
strip_header(V, Data) ->
    case Data of
        <<Prefix:3/binary, _:12/binary, Rest/binary>> ->
            case Prefix =:= version_text(V) of
                true ->
                    Rest;

                false ->
                    Data
            end;

        _ ->
            Data
    end.

-spec ecb_decrypt(bitstring(), bitstring()) -> {ok, bitstring()} | {error, nil}.
ecb_decrypt(Key, Data) ->
    Size = erlang:byte_size(Data),
    case {Size, Size rem 16} of
        {0, _} ->
            {ok, <<>>};

        {_, 0} ->
            Plain = tuya_ffi:aes_ecb(Key, Data, false),
            case gleam_stdlib:bit_array_slice(Plain, Size - 1, 1) of
                {ok, <<N>>} when (N >= 1) andalso (N =< 16) ->
                    gleam_stdlib:bit_array_slice(Plain, 0, Size - N);

                _ ->
                    {error, nil}
            end;

        {_, _} ->
            {error, nil}
    end.

-spec plain_55aa(version(), bitstring(), bitstring()) -> {ok, bitstring()} | {error, nil}.
-doc(~" 3.3 puts its version header outside the ciphertext, 3.4 inside.").
plain_55aa(V, Key, Data) ->
    case V of
        v33 ->
            ecb_decrypt(Key, strip_header(V, Data));

        _ ->
            _pipe = ecb_decrypt(Key, Data),
            gleam@result:map(_pipe, fun(_capture) ->
                strip_header(V, _capture)
            end)
    end.

-spec retcode(bitstring()) -> {integer(), bitstring()}.
-doc(~" Replies start with a return code, which is small; anything else there is
 the payload itself (\"3.3...\" or ciphertext).").
retcode(Body) ->
    case Body of
        <<Code:32, Rest/binary>> ->
            case erlang:'band'(Code, 4294967040) of
                0 ->
                    {Code, Rest};

                _ ->
                    {0, Body}
            end;

        _ ->
            {0, Body}
    end.

-spec checks(version(), bitstring(), bitstring(), bitstring()) -> boolean().
checks(V, Key, Signed, Check) ->
    case {V, Check} of
        {v33, <<Crc:32>>} ->
            erlang:crc32(Signed) =:= Crc;

        {v33, _} ->
            false;

        {_, _} ->
            tuya_ffi:hmac(Key, Signed) =:= Check
    end.

-spec decode_55aa(version(), bitstring(), bitstring(), integer(), integer(), integer()) -> {ok, frame()} | {error, error()}.
decode_55aa(V, Key, Raw, Seq, Cmd, Len) ->
    End = case V of
        v33 ->
            8;

        _ ->
            36
    end,
    case Len >= End of
        false ->
            {error, short_frame};

        true ->
            Signed_len = (16 + Len) - End,
            case gleam_stdlib:bit_array_slice(Raw, 0, Signed_len) of
                {ok, Signed} ->
                    case gleam_stdlib:bit_array_slice(Raw, Signed_len, End - 4) of
                        {ok, Check} ->
                            case gleam_stdlib:bit_array_slice(Signed, 16, Signed_len - 16) of
                                {ok, Body} ->
                                    case checks(V, Key, Signed, Check) of
                                        false ->
                                            {error, bad_checksum};

                                        true ->
                                            {Retcode, Data} = retcode(Body),
                                            case plain_55aa(V, Key, Data) of
                                                {ok, Payload} ->
                                                    {ok, {frame, Seq, Cmd, Retcode, Payload}};

                                                {error, nil} ->
                                                    {error, bad_cipher}
                                            end
                                    end;

                                _value ->
                                    erlang:error(#{
                                        gleam_error => let_assert,
                                        message => ~"Pattern match failed, no pattern matched the value.",
                                        file => ~"src/tuya.gleam",
                                        module => ~"tuya",
                                        function => ~"decode_55aa",
                                        line => 391,
                                        value => _value,
                                        start => 10541,
                                        'end' => 10607,
                                        pattern_start => 10552,
                                        pattern_end => 10560
                                    })
                            end;

                        _value@1 ->
                            erlang:error(#{
                                gleam_error => let_assert,
                                message => ~"Pattern match failed, no pattern matched the value.",
                                file => ~"src/tuya.gleam",
                                module => ~"tuya",
                                function => ~"decode_55aa",
                                line => 390,
                                value => _value@1,
                                start => 10470,
                                'end' => 10534,
                                pattern_start => 10481,
                                pattern_end => 10490
                            })
                    end;

                _value@2 ->
                    erlang:error(#{
                        gleam_error => let_assert,
                        message => ~"Pattern match failed, no pattern matched the value.",
                        file => ~"src/tuya.gleam",
                        module => ~"tuya",
                        function => ~"decode_55aa",
                        line => 389,
                        value => _value@2,
                        start => 10404,
                        'end' => 10463,
                        pattern_start => 10415,
                        pattern_end => 10425
                    })
            end
    end.

-spec decode_6699(bitstring(), bitstring(), bitstring()) -> {ok, frame()} | {error, error()}.
decode_6699(Key, Aad, Rest) ->
    case Aad of
        <<_:16, Seq:32, Cmd:32, Len:32>> ->
            Cipher_len = Len - 28,
            case (Len >= 28) andalso (erlang:byte_size(Rest) =:= (Len + 4)) of
                false ->
                    {error, short_frame};

                true ->
                    case gleam_stdlib:bit_array_slice(Rest, 0, 12) of
                        {ok, Iv} ->
                            case gleam_stdlib:bit_array_slice(Rest, 12, Cipher_len) of
                                {ok, Cipher} ->
                                    case gleam_stdlib:bit_array_slice(Rest, 12 + Cipher_len, 16) of
                                        {ok, Tag} ->
                                            case tuya_ffi:gcm_decrypt(Key, Iv, Cipher, Aad, Tag) of
                                                {error, nil} ->
                                                    {error, bad_checksum};

                                                {ok, Plain} ->
                                                    {Retcode, Data} = retcode(Plain),
                                                    {ok, {frame, Seq, Cmd, Retcode, strip_header(v35, Data)}}
                                            end;

                                        _value ->
                                            erlang:error(#{
                                                gleam_error => let_assert,
                                                message => ~"Pattern match failed, no pattern matched the value.",
                                                file => ~"src/tuya.gleam",
                                                module => ~"tuya",
                                                function => ~"decode_6699",
                                                line => 414,
                                                value => _value,
                                                start => 11295,
                                                'end' => 11358,
                                                pattern_start => 11306,
                                                pattern_end => 11313
                                            })
                                    end;

                                _value@1 ->
                                    erlang:error(#{
                                        gleam_error => let_assert,
                                        message => ~"Pattern match failed, no pattern matched the value.",
                                        file => ~"src/tuya.gleam",
                                        module => ~"tuya",
                                        function => ~"decode_6699",
                                        line => 413,
                                        value => _value@1,
                                        start => 11227,
                                        'end' => 11288,
                                        pattern_start => 11238,
                                        pattern_end => 11248
                                    })
                            end;

                        _value@2 ->
                            erlang:error(#{
                                gleam_error => let_assert,
                                message => ~"Pattern match failed, no pattern matched the value.",
                                file => ~"src/tuya.gleam",
                                module => ~"tuya",
                                function => ~"decode_6699",
                                line => 412,
                                value => _value@2,
                                start => 11172,
                                'end' => 11220,
                                pattern_start => 11183,
                                pattern_end => 11189
                            })
                    end
            end;

        _value@3 ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/tuya.gleam",
                module => ~"tuya",
                function => ~"decode_6699",
                line => 407,
                value => _value@3,
                start => 10984,
                'end' => 11033,
                pattern_start => 10995,
                pattern_end => 11027
            })
    end.

-spec decode(version(), bitstring(), bitstring()) -> {ok, frame()} | {error, error()}.
-doc(~" A frame from the device: checked, decrypted, the return code and version
 header taken off.").
decode(V, Key, Raw) ->
    case {V, Raw} of
        {v35, <<26265:32, Aad:14/binary, Rest/binary>>} ->
            decode_6699(Key, Aad, Rest);

        {v35, _} ->
            {error, bad_frame};

        {_, <<21930:32, Seq:32, Cmd:32, Len:32, Rest@1/binary>>} ->
            case erlang:byte_size(Rest@1) =:= Len of
                true ->
                    decode_55aa(V, Key, Raw, Seq, Cmd, Len);

                false ->
                    {error, bad_frame}
            end;

        {_, _} ->
            {error, bad_frame}
    end.

-spec dps(bitstring()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, nil}.
dps(Payload) ->
    Points = gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_string/1}, {decoder, fun gleam@dynamic@decode:decode_dynamic/1}),
    Decoder = gleam@dynamic@decode:one_of(gleam@dynamic@decode:at([~"dps"], Points), [gleam@dynamic@decode:at([~"data", ~"dps"], Points)]),
    _pipe = gleam@json:parse_bits(Payload, Decoder),
    gleam@result:replace_error(_pipe, nil).

-spec recv(socket(), integer(), integer()) -> {ok, bitstring()} | {error, error()}.
recv(Socket, N, Deadline) ->
    tuya_ffi:recv(Socket, N, gleam@int:max(0, Deadline - tuya_ffi:monotonic_ms())).

-spec rest(socket(), bitstring(), integer(), integer()) -> {ok, bitstring()} | {error, error()}.
rest(Socket, Head, N, Deadline) ->
    gleam@result:map(recv(Socket, N, Deadline), fun(Body) ->
        gleam@bit_array:append(Head, Body)
    end).

-spec recv_frame(socket(), integer()) -> {ok, bitstring()} | {error, error()}.
recv_frame(Socket, Deadline) ->
    gleam@result:'try'(recv(Socket, 4, Deadline), fun(Prefix) ->
        case Prefix of
            <<21930:32>> ->
                gleam@result:'try'(recv(Socket, 12, Deadline), fun(Head) ->
                    case Head of
                        <<_:64, Len:32>> when Len =< 65536 ->
                            rest(Socket, <<Prefix/bitstring, Head/bitstring>>, Len, Deadline);

                        _ ->
                            {error, bad_frame}
                    end
                end);

            <<26265:32>> ->
                gleam@result:'try'(recv(Socket, 14, Deadline), fun(Head) ->
                    case Head of
                        <<_:80, Len:32>> when Len =< 65536 ->
                            rest(Socket, <<Prefix/bitstring, Head/bitstring>>, Len + 4, Deadline);

                        _ ->
                            {error, bad_frame}
                    end
                end);

            _ ->
                {error, bad_frame}
        end
    end).

-spec await(socket(), version(), bitstring(), integer(), integer(), boolean()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
-doc(~" Read until a frame carries dps. The device may first acknowledge with an
 empty frame, or send a heartbeat; an acknowledgement and then silence is
 still success, with nothing to report.").
await(Socket, V, Key, Seq, Deadline, Acked) ->
    case recv_frame(Socket, Deadline) of
        {ok, Raw} ->
            gleam@result:'try'(decode(V, Key, Raw), fun(Frame) ->
                case dps(erlang:element(5, Frame)) of
                    {ok, Dps} ->
                        {ok, Dps};

                    {error, nil} ->
                        await(Socket, V, Key, Seq, Deadline, Acked orelse (erlang:element(2, Frame) =:= Seq))
                end
            end);

        {error, timed_out} when Acked ->
            {ok, maps:new()};

        {error, E} ->
            {error, E}
    end.

-spec version_header(version()) -> bitstring().
version_header(V) ->
    <<(version_text(V))/bitstring, 0:96>>.

-spec with_header(version(), integer(), bitstring()) -> bitstring().
with_header(V, Cmd, Payload) ->
    case gleam@list:contains([10, 16, 18, 9, 3, 4, 5, 64], Cmd) of
        true ->
            Payload;

        false ->
            gleam@bit_array:append(version_header(V), Payload)
    end.

-spec ecb_encrypt(bitstring(), bitstring()) -> bitstring().
ecb_encrypt(Key, Data) ->
    N = 16 - (erlang:byte_size(Data) rem 16),
    Padding = gleam_stdlib:bit_array_concat(gleam@list:repeat(<<N>>, N)),
    tuya_ffi:aes_ecb(Key, gleam@bit_array:append(Data, Padding), true).

-spec encode(version(), bitstring(), integer(), integer(), bitstring()) -> bitstring().
-doc(~" A frame from us to the device.").
encode(V, Key, Seq, Cmd, Payload) ->
    case V of
        v33 ->
            Encrypted = ecb_encrypt(Key, Payload),
            Body = case gleam@list:contains([10, 16, 18, 9, 3, 4, 5, 64], Cmd) of
                true ->
                    Encrypted;

                false ->
                    gleam@bit_array:append(version_header(V), Encrypted)
            end,
            Len = erlang:byte_size(Body) + 8,
            Signed = <<21930:32, Seq:32, Cmd:32, Len:32, Body/bitstring>>,
            Crc = erlang:crc32(Signed),
            <<Signed/bitstring, Crc:32, 43605:32>>;

        v34 ->
            Encrypted@1 = ecb_encrypt(Key, with_header(V, Cmd, Payload)),
            Len@1 = erlang:byte_size(Encrypted@1) + 36,
            Signed@1 = <<21930:32, Seq:32, Cmd:32, Len@1:32, Encrypted@1/bitstring>>,
            <<Signed@1/bitstring, (tuya_ffi:hmac(Key, Signed@1))/bitstring, 43605:32>>;

        v35 ->
            Plain = with_header(V, Cmd, Payload),
            Iv = crypto:strong_rand_bytes(12),
            Len@2 = erlang:byte_size(Plain) + 28,
            Aad = <<0:16, Seq:32, Cmd:32, Len@2:32>>,
            {Cipher, Tag} = tuya_ffi:gcm_encrypt(Key, Iv, Plain, Aad),
            <<26265:32, Aad/bitstring, Iv/bitstring, Cipher/bitstring, Tag/bitstring, 39270:32>>
    end.

-spec message(version(), binary(), request(), integer()) -> {integer(), bitstring()}.
message(V, Id, What, Now) ->
    T = gleam@json:string(erlang:integer_to_binary(Now)),
    {Cmd, Body} = case {V, What} of
        {v33, 'query'} ->
            {10, gleam@json:object([{~"gwId", gleam@json:string(Id)}, {~"devId", gleam@json:string(Id)}, {~"uid", gleam@json:string(Id)}, {~"t", T}])};

        {v33, {set, Dps}} ->
            {7, gleam@json:object([{~"devId", gleam@json:string(Id)}, {~"uid", gleam@json:string(Id)}, {~"t", T}, {~"dps", gleam@json:object(Dps)}])};

        {_, 'query'} ->
            {16, gleam@json:object([])};

        {_, {set, Dps@1}} ->
            {13, gleam@json:object([{~"protocol", gleam@json:int(5)}, {~"t", gleam@json:int(Now)}, {~"data", gleam@json:object([{~"dps", gleam@json:object(Dps@1)}])}])}
    end,
    {Cmd, gleam_stdlib:identity(gleam@json:to_string(Body))}.

-spec ask(socket(), version(), binary(), bitstring(), integer(), request()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
ask(Socket, V, Id, Key, Seq, What) ->
    {Cmd, Payload} = message(V, Id, What, tuya_ffi:unix_seconds()),
    gleam@result:'try'(tuya_ffi:send(Socket, encode(V, Key, Seq, Cmd, Payload)), fun(_) ->
        await(Socket, V, Key, Seq, deadline(), false)
    end).

-spec session_key(version(), bitstring(), bitstring(), bitstring()) -> bitstring().
-doc(~" 3.4: the nonces XORed, encrypted under the local key. 3.5: the same
 under GCM, the local nonce's first 12 bytes the IV.").
session_key(V, Key, Local, Remote) ->
    Mixed = crypto:exor(Local, Remote),
    case {V, Local} of
        {v35, <<Iv:12/binary, _/binary>>} ->
            erlang:element(1, tuya_ffi:gcm_encrypt(Key, Iv, Mixed, <<>>));

        {_, _} ->
            tuya_ffi:aes_ecb(Key, Mixed, true)
    end.

-spec agree(socket(), version(), bitstring(), bitstring(), bitstring()) -> {ok, {bitstring(), integer()}} | {error, error()}.
-doc(~" The reply is the device's nonce and an HMAC of ours, proving it has the
 key; ours of its nonce finishes the swap.").
agree(Socket, V, Key, Local, Payload) ->
    case gleam_stdlib:bit_array_slice(Payload, erlang:byte_size(Payload) - 48, 48) of
        {ok, <<Remote:16/binary, Mac:32/binary>>} ->
            case tuya_ffi:hmac(Key, Local) =:= Mac of
                true ->
                    Finish = encode(V, Key, 2, 5, tuya_ffi:hmac(Key, Remote)),
                    gleam@result:'try'(tuya_ffi:send(Socket, Finish), fun(_) ->
                        {ok, {session_key(V, Key, Local, Remote), 3}}
                    end);

                false ->
                    {error, wrong_key}
            end;

        _ ->
            {error, bad_handshake}
    end.

-spec session(socket(), version(), bitstring()) -> {ok, {bitstring(), integer()}} | {error, error()}.
-doc(~" The key to use from here, and the next sequence number.").
session(Socket, V, Key) ->
    case V of
        v33 ->
            {ok, {Key, 1}};

        _ ->
            Local = crypto:strong_rand_bytes(16),
            gleam@result:'try'(tuya_ffi:send(Socket, encode(V, Key, 1, 3, Local)), fun(_) ->
                gleam@result:'try'(recv_frame(Socket, deadline()), fun(Raw) ->
                    gleam@result:'try'(decode(V, Key, Raw), fun(Frame) ->
                        case erlang:element(3, Frame) =:= 4 of
                            true ->
                                agree(Socket, V, Key, Local, erlang:element(5, Frame));

                            false ->
                                {error, bad_handshake}
                        end
                    end)
                end)
            end)
    end.

-spec exchange(device(), version(), request()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
exchange(Device, V, What) ->
    gleam@result:'try'(tuya_ffi:connect(erlang:element(2, Device), erlang:element(3, Device), 3000), fun(Socket) ->
        Answer = begin
            gleam@result:'try'(session(Socket, V, erlang:element(5, Device)), fun(_use0) ->
                {Key, Seq} = _use0,
                ask(Socket, V, erlang:element(4, Device), Key, Seq, What)
            end)
        end,
        tuya_ffi:close(Socket),
        Answer
    end).

-spec try_versions(device(), request(), list(version()), gleam@option:option(version())) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
try_versions(Device, What, Order, Known) ->
    case Order of
        [] ->
            {error, no_version_answered};

        [V | Rest] ->
            case exchange(Device, V, What) of
                {ok, Dps} ->
                    case Known =:= {some, V} of
                        true ->
                            nil;

                        false ->
                            tuya_ffi:remember(erlang:element(2, Device), erlang:element(4, Device), V)
                    end,
                    {ok, Dps};

                {error, {connect, _} = E} ->
                    {error, E};

                {error, _} ->
                    try_versions(Device, What, Rest, Known)
            end
    end.

-spec by_version(device(), request()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
by_version(Device, What) ->
    case erlang:element(6, Device) of
        {some, V} ->
            exchange(Device, V, What);

        none ->
            Known = tuya_ffi:remembered(erlang:element(2, Device), erlang:element(4, Device)),
            Order = case Known of
                none ->
                    [v35, v34, v33];

                {some, V@1} ->
                    [V@1 | gleam@list:filter([v35, v34, v33], fun(Other) ->
                        Other /= V@1
                    end)]
            end,
            try_versions(Device, What, Order, Known)
    end.

-spec request(device(), request()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
request(Device, What) ->
    case erlang:byte_size(erlang:element(5, Device)) of
        16 ->
            _pipe = tuya_ffi:exclusive(erlang:element(2, Device), fun() ->
                by_version(Device, What)
            end),
            gleam@result:unwrap(_pipe, {error, busy});

        _ ->
            {error, bad_key_length}
    end.

-spec 'query'(device()) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
'query'(Device) ->
    request(Device, 'query').

-spec set(device(), list({binary(), gleam@json:json()})) -> {ok, gleam@dict:dict(binary(), gleam@dynamic:dynamic_())} | {error, error()}.
-doc(~" What the device reported back, often just what changed, and an empty
 map if it only acknowledged.").
set(Device, Dps) ->
    request(Device, {set, Dps}).

