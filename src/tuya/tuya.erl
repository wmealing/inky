-module(tuya).

%% A Tuya device's local protocol (TCP 6668), which Arlec Grid Connect gear
%% and most cheap Wi-Fi plugs and bulbs speak underneath. Talks to one device
%% by its id and local key, both from Tuya's cloud (sys.config.example says
%% how): the key can't be had from the network.
%%
%% Three versions, each framed and encrypted differently:
%%   3.3  55AA frames, CRC32, AES-128-ECB under the local key;
%%   3.4  55AA frames, HMAC-SHA256, AES-128-ECB under a session key agreed
%%        first (nonces swapped under the local key);
%%   3.5  6699 frames, AES-128-GCM under a session key agreed the same way.
%% A device answers only its own version and drops anything else, so with no
%% version given each is tried, newest first, and the one that worked is
%% remembered (persistent_term) for next time.
%%
%% A device's state is its data points (dps), a map from number (as a
%% binary, <<"20">>) to value. query/1 reads them, set/2 writes some. One
%% connection per request: connect, agree a key, ask, close. The devices take
%% few connections at once, so requests to one host wait their turn.

-export([query/1, set/2]).
%% Pure, for tests.
-export([encode/5, decode/3, session_key/4, dps/1]).

-define(PORT, 6668).
-define(CONNECT_TIMEOUT, 3000).
-define(REPLY_TIMEOUT, 3000).
-define(VERSIONS, [<<"3.5">>, <<"3.4">>, <<"3.3">>]).

-define(CONTROL, 7).
-define(STATUS, 8).
-define(HEART_BEAT, 9).
-define(DP_QUERY, 10).
-define(CONTROL_NEW, 13).
-define(DP_QUERY_NEW, 16).
-define(UPDATEDPS, 18).
-define(NEG_START, 3).
-define(NEG_RESP, 4).
-define(NEG_FINISH, 5).
-define(LAN_EXT_STREAM, 64).
%% Sent without the version header ("3.x" and 12 zero bytes).
-define(NO_HEADER, [?DP_QUERY, ?DP_QUERY_NEW, ?UPDATEDPS, ?HEART_BEAT,
                    ?NEG_START, ?NEG_RESP, ?NEG_FINISH, ?LAN_EXT_STREAM]).

-type device() :: #{host := binary() | string(), id := binary(), key := binary(),
                    version => binary() | auto, port => inet:port_number()}.
-type dps() :: #{binary() => term()}.
-export_type([device/0, dps/0]).

-spec query(device()) -> {ok, dps()} | {error, term()}.
query(Dev) ->
    request(Dev, query).

%% {ok, Dps}: what the device reported back, often just what changed, and
%% #{} if it only acknowledged.
-spec set(device(), dps()) -> {ok, dps()} | {error, term()}.
set(Dev, Dps) when is_map(Dps) ->
    request(Dev, {set, Dps}).

request(#{host := Host, key := Key} = Dev, What) when byte_size(Key) =:= 16 ->
    case global:trans({?MODULE, Host}, fun() -> versions(Dev, What) end, [node()], 10) of
        aborted -> {error, busy};
        Result -> Result
    end;
request(_Dev, _What) ->
    {error, bad_key_length}.

versions(Dev, What) ->
    case maps:get(version, Dev, auto) of
        auto ->
            Known = remembered(Dev),
            Order = case Known of
                        undefined -> ?VERSIONS;
                        _ -> [Known | lists:delete(Known, ?VERSIONS)]
                    end,
            try_versions(Dev, What, Order, Known);
        V ->
            exchange(Dev#{version => V}, What)
    end.

try_versions(_Dev, _What, [], _Known) ->
    {error, no_version_answered};
try_versions(Dev, What, [V | Rest], Known) ->
    case exchange(Dev#{version => V}, What) of
        {ok, _} = Ok ->
            V =/= Known andalso persistent_term:put(memory_key(Dev), V),
            Ok;
        {error, {connect, _}} = Err ->
            Err;
        {error, _} ->
            try_versions(Dev, What, Rest, Known)
    end.

remembered(Dev) ->
    persistent_term:get(memory_key(Dev), undefined).

memory_key(#{host := Host, id := Id}) ->
    {?MODULE, version, Host, Id}.

exchange(#{host := Host} = Dev, What) ->
    Port = maps:get(port, Dev, ?PORT),
    Opts = [binary, {active, false}, {packet, raw}, {nodelay, true}],
    case gen_tcp:connect(to_list(Host), Port, Opts, ?CONNECT_TIMEOUT) of
        {ok, S} ->
            try
                case session(S, Dev) of
                    {ok, Key, Seq} -> ask(S, Dev, Key, Seq, What);
                    {error, _} = Err -> Err
                end
            after
                gen_tcp:close(S)
            end;
        {error, Reason} ->
            {error, {connect, Reason}}
    end.

%% {ok, Key to use from here, next sequence number}.
session(_S, #{version := <<"3.3">>, key := Key}) ->
    {ok, Key, 1};
session(S, #{version := V, key := Key}) ->
    Local = crypto:strong_rand_bytes(16),
    case gen_tcp:send(S, encode(V, Key, 1, ?NEG_START, Local)) of
        ok ->
            case recv_frame(S, deadline()) of
                {ok, Frame} ->
                    case decode(V, Key, Frame) of
                        {ok, #{cmd := ?NEG_RESP, payload := P}} -> agree(S, V, Key, Local, P);
                        {ok, _} -> {error, bad_handshake};
                        {error, _} = Err -> Err
                    end;
                {error, _} = Err ->
                    Err
            end;
        {error, _} = Err ->
            Err
    end.

%% The reply is the device's nonce and an HMAC of ours, proving it has the
%% key; ours of its nonce finishes the swap.
agree(S, V, Key, Local, P) when byte_size(P) >= 48 ->
    <<Remote:16/binary, Mac:32/binary>> = binary:part(P, byte_size(P) - 48, 48),
    case crypto:mac(hmac, sha256, Key, Local) of
        Mac ->
            Finish = encode(V, Key, 2, ?NEG_FINISH, crypto:mac(hmac, sha256, Key, Remote)),
            case gen_tcp:send(S, Finish) of
                ok -> {ok, session_key(V, Key, Local, Remote), 3};
                {error, _} = Err -> Err
            end;
        _ ->
            {error, wrong_key}
    end;
agree(_S, _V, _Key, _Local, _P) ->
    {error, bad_handshake}.

-spec session_key(binary(), binary(), binary(), binary()) -> binary().
session_key(<<"3.4">>, Key, Local, Remote) ->
    crypto:crypto_one_time(aes_128_ecb, Key, crypto:exor(Local, Remote), true);
session_key(<<"3.5">>, Key, <<Iv:12/binary, _/binary>> = Local, Remote) ->
    {Cipher, _Tag} = crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv,
                                                 crypto:exor(Local, Remote), <<>>, true),
    Cipher.

ask(S, #{version := V, id := Id} = Dev, Key, Seq, What) ->
    {Cmd, Payload} = message(V, Id, What),
    case gen_tcp:send(S, encode(V, Key, Seq, Cmd, Payload)) of
        ok -> await(S, Dev, Key, Seq, deadline(), false);
        {error, _} = Err -> Err
    end.

message(<<"3.3">>, Id, query) ->
    T = integer_to_binary(erlang:system_time(second)),
    {?DP_QUERY, json(#{<<"gwId">> => Id, <<"devId">> => Id, <<"uid">> => Id, <<"t">> => T})};
message(<<"3.3">>, Id, {set, Dps}) ->
    T = integer_to_binary(erlang:system_time(second)),
    {?CONTROL, json(#{<<"devId">> => Id, <<"uid">> => Id, <<"t">> => T, <<"dps">> => Dps})};
message(_V, _Id, query) ->
    {?DP_QUERY_NEW, <<"{}">>};
message(_V, _Id, {set, Dps}) ->
    {?CONTROL_NEW, json(#{<<"protocol">> => 5, <<"t">> => erlang:system_time(second),
                          <<"data">> => #{<<"dps">> => Dps}})}.

json(Term) ->
    iolist_to_binary(json:encode(Term)).

%% Read until a frame carries dps. The device may first acknowledge with an
%% empty frame, or send a heartbeat; an acknowledgement and then silence is
%% still success, with nothing to report.
await(S, #{version := V} = Dev, Key, Seq, Deadline, Acked) ->
    case recv_frame(S, Deadline) of
        {ok, Frame} ->
            case decode(V, Key, Frame) of
                {ok, #{seq := FSeq, payload := P}} ->
                    case dps(P) of
                        {ok, Dps} -> {ok, Dps};
                        none -> await(S, Dev, Key, Seq, Deadline, Acked orelse FSeq =:= Seq)
                    end;
                {error, _} = Err ->
                    Err
            end;
        {error, timeout} when Acked ->
            {ok, #{}};
        {error, _} = Err ->
            Err
    end.

-spec dps(binary()) -> {ok, dps()} | none.
dps(Payload) ->
    try json:decode(Payload) of
        #{<<"dps">> := D} when is_map(D) -> {ok, D};
        #{<<"data">> := #{<<"dps">> := D}} when is_map(D) -> {ok, D};
        _ -> none
    catch
        error:_ -> none
    end.

%%--------------------------------------------------------------------
%% Frames (pure)
%%--------------------------------------------------------------------

%% A frame from us to the device.
-spec encode(binary(), binary(), non_neg_integer(), non_neg_integer(), binary()) -> binary().
encode(<<"3.3">> = V, Key, Seq, Cmd, Payload) ->
    Enc = ecb_encrypt(Key, Payload),
    Body = case lists:member(Cmd, ?NO_HEADER) of
               true -> Enc;
               false -> <<(version_header(V))/binary, Enc/binary>>
           end,
    Head = <<16#55AA:32, Seq:32, Cmd:32, (byte_size(Body) + 8):32>>,
    Crc = erlang:crc32(<<Head/binary, Body/binary>>),
    <<Head/binary, Body/binary, Crc:32, 16#AA55:32>>;
encode(<<"3.4">> = V, Key, Seq, Cmd, Payload) ->
    Enc = ecb_encrypt(Key, with_header(V, Cmd, Payload)),
    Head = <<16#55AA:32, Seq:32, Cmd:32, (byte_size(Enc) + 36):32>>,
    Mac = crypto:mac(hmac, sha256, Key, <<Head/binary, Enc/binary>>),
    <<Head/binary, Enc/binary, Mac/binary, 16#AA55:32>>;
encode(<<"3.5">> = V, Key, Seq, Cmd, Payload) ->
    Plain = with_header(V, Cmd, Payload),
    Iv = crypto:strong_rand_bytes(12),
    Head = <<16#6699:32, 0:16, Seq:32, Cmd:32, (byte_size(Plain) + 28):32>>,
    <<_:4/binary, Aad/binary>> = Head,
    {Cipher, Tag} = crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv, Plain, Aad, true),
    <<Head/binary, Iv/binary, Cipher/binary, Tag/binary, 16#9966:32>>.

%% A frame from the device: checked, decrypted, the return code and version
%% header taken off.
-spec decode(binary(), binary(), binary()) ->
    {ok, #{seq := integer(), cmd := integer(), retcode := integer(), payload := binary()}}
    | {error, term()}.
decode(V, Key, <<16#55AA:32, Seq:32, Cmd:32, Len:32, Rest/binary>> = Frame)
  when V =/= <<"3.5">>, byte_size(Rest) =:= Len ->
    End = case V of <<"3.3">> -> 8; <<"3.4">> -> 36 end,
    case Len >= End of
        true ->
            Signed = binary:part(Frame, 0, 16 + Len - End),
            <<_:16/binary, Body/binary>> = Signed,
            Check = binary:part(Frame, 16 + Len - End, End - 4),
            case checks(V, Key, Signed, Check) of
                true ->
                    {Ret, Data} = retcode(Body),
                    case plain_55aa(V, Key, Data) of
                        {ok, P} -> {ok, #{seq => Seq, cmd => Cmd, retcode => Ret, payload => P}};
                        error -> {error, bad_cipher}
                    end;
                false ->
                    {error, bad_checksum}
            end;
        false ->
            {error, short_frame}
    end;
decode(<<"3.5">> = V, Key, <<16#6699:32, Aad:14/binary, Rest/binary>>) ->
    <<_:16, Seq:32, Cmd:32, Len:32>> = Aad,
    case Len >= 28 andalso byte_size(Rest) =:= Len + 4 of
        true ->
            CLen = Len - 28,
            <<Iv:12/binary, Cipher:CLen/binary, Tag:16/binary, 16#9966:32>> = Rest,
            case crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv, Cipher, Aad, Tag, false) of
                error ->
                    {error, bad_checksum};
                Plain ->
                    {Ret, Data} = retcode(Plain),
                    {ok, #{seq => Seq, cmd => Cmd, retcode => Ret,
                           payload => strip_header(V, Data)}}
            end;
        false ->
            {error, short_frame}
    end;
decode(_V, _Key, _Frame) ->
    {error, bad_frame}.

checks(<<"3.3">>, _Key, Signed, <<Crc:32>>) ->
    erlang:crc32(Signed) =:= Crc;
checks(<<"3.4">>, Key, Signed, Mac) ->
    crypto:mac(hmac, sha256, Key, Signed) =:= Mac.

%% Replies start with a return code, which is small; anything else there is
%% the payload itself ("3.3..." or ciphertext).
retcode(<<R:32, Rest/binary>>) when R band 16#FFFFFF00 =:= 0 -> {R, Rest};
retcode(Body) -> {0, Body}.

%% 3.3 puts its version header outside the ciphertext, 3.4 inside.
plain_55aa(<<"3.3">> = V, Key, Data) ->
    ecb_decrypt(Key, strip_header(V, Data));
plain_55aa(<<"3.4">> = V, Key, Data) ->
    case ecb_decrypt(Key, Data) of
        {ok, P} -> {ok, strip_header(V, P)};
        error -> error
    end.

version_header(V) ->
    <<V/binary, 0:96>>.

with_header(V, Cmd, Payload) ->
    case lists:member(Cmd, ?NO_HEADER) of
        true -> Payload;
        false -> <<(version_header(V))/binary, Payload/binary>>
    end.

strip_header(V, <<V:3/binary, _:12/binary, Rest/binary>>) -> Rest;
strip_header(_V, Data) -> Data.

ecb_encrypt(Key, Data) ->
    N = 16 - byte_size(Data) rem 16,
    crypto:crypto_one_time(aes_128_ecb, Key, <<Data/binary, (binary:copy(<<N>>, N))/binary>>, true).

ecb_decrypt(_Key, <<>>) ->
    {ok, <<>>};
ecb_decrypt(Key, Data) when byte_size(Data) rem 16 =:= 0 ->
    Plain = crypto:crypto_one_time(aes_128_ecb, Key, Data, false),
    N = binary:last(Plain),
    case N >= 1 andalso N =< 16 of
        true -> {ok, binary:part(Plain, 0, byte_size(Plain) - N)};
        false -> error
    end;
ecb_decrypt(_Key, _Data) ->
    error.

%%--------------------------------------------------------------------
%% Socket
%%--------------------------------------------------------------------

recv_frame(S, Deadline) ->
    case recv(S, 4, Deadline) of
        {ok, <<16#55AA:32>> = Prefix} ->
            case recv(S, 12, Deadline) of
                {ok, <<_:64, Len:32>> = Head} when Len =< 65536 ->
                    rest(S, <<Prefix/binary, Head/binary>>, Len, Deadline);
                {ok, _} -> {error, bad_frame};
                {error, _} = Err -> Err
            end;
        {ok, <<16#6699:32>> = Prefix} ->
            case recv(S, 14, Deadline) of
                {ok, <<_:80, Len:32>> = Head} when Len =< 65536 ->
                    rest(S, <<Prefix/binary, Head/binary>>, Len + 4, Deadline);
                {ok, _} -> {error, bad_frame};
                {error, _} = Err -> Err
            end;
        {ok, _} ->
            {error, bad_frame};
        {error, _} = Err ->
            Err
    end.

rest(S, Head, N, Deadline) ->
    case recv(S, N, Deadline) of
        {ok, Body} -> {ok, <<Head/binary, Body/binary>>};
        {error, _} = Err -> Err
    end.

recv(S, N, Deadline) ->
    gen_tcp:recv(S, N, max(0, Deadline - erlang:monotonic_time(millisecond))).

deadline() ->
    erlang:monotonic_time(millisecond) + ?REPLY_TIMEOUT.

to_list(H) when is_binary(H) -> binary_to_list(H);
to_list(H) -> H.
