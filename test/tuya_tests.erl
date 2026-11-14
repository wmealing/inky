-module(tuya_tests).

-include_lib("eunit/include/eunit.hrl").

-define(KEY, <<"0123456789abcdef">>).

%% A 3.3 status reply built by hand from the protocol description: header,
%% return code, ECB ciphertext of the JSON, CRC32, suffix.
v33_reply_test() ->
    Json = <<"{\"devId\":\"x\",\"dps\":{\"20\":true,\"22\":500}}">>,
    Pad = 16 - byte_size(Json) rem 16,
    Enc = crypto:crypto_one_time(aes_128_ecb, ?KEY, <<Json/binary, (binary:copy(<<Pad>>, Pad))/binary>>, true),
    Body = <<0:32, Enc/binary>>,
    Head = <<16#55AA:32, 1:32, 10:32, (byte_size(Body) + 8):32>>,
    Frame = <<Head/binary, Body/binary, (erlang:crc32(<<Head/binary, Body/binary>>)):32, 16#AA55:32>>,
    {ok, #{cmd := 10, seq := 1, retcode := 0, payload := P}} = tuya:decode(<<"3.3">>, ?KEY, Frame),
    ?assertEqual({ok, #{<<"20">> => true, <<"22">> => 500}}, tuya:dps(P)).

%% A 3.3 control frame carries "3.3" and 12 zero bytes before the ciphertext;
%% a query doesn't.
v33_header_test() ->
    <<_:16/binary, "3.3", 0:96, _/binary>> = tuya:encode(<<"3.3">>, ?KEY, 1, 7, <<"{}">>),
    <<_:16/binary, Enc:16/binary, _Crc:32, 16#AA55:32>> = tuya:encode(<<"3.3">>, ?KEY, 1, 10, <<"{}">>),
    ?assertEqual(<<"{}", (binary:copy(<<14>>, 14))/binary>>,
                 crypto:crypto_one_time(aes_128_ecb, ?KEY, Enc, false)).

bad_crc_test() ->
    F = tuya:encode(<<"3.3">>, ?KEY, 1, 10, <<"{}">>),
    N = byte_size(F) - 5,
    <<A:N/binary, B, C/binary>> = F,
    ?assertEqual({error, bad_checksum}, tuya:decode(<<"3.3">>, ?KEY, <<A/binary, (B bxor 1), C/binary>>)).

%% 3.4 and 3.5 put the version header inside the ciphertext; decode takes it
%% off again.
roundtrip_test_() ->
    [?_assertMatch({ok, #{seq := 7, cmd := 13, payload := <<"{\"a\":1}">>}},
                   tuya:decode(V, ?KEY, tuya:encode(V, ?KEY, 7, 13, <<"{\"a\":1}">>)))
     || V <- [<<"3.3">>, <<"3.4">>, <<"3.5">>]].

wrong_key_test_() ->
    [?_assertEqual({error, bad_checksum},
                   tuya:decode(V, <<"fedcba9876543210">>, tuya:encode(V, ?KEY, 1, 16, <<"{}">>)))
     || V <- [<<"3.4">>, <<"3.5">>]].

%% 3.4: the nonces XORed, encrypted under the local key. 3.5: the same under
%% GCM with the local nonce's first 12 bytes as the IV.
session_key_test() ->
    L = <<1:128>>, R = <<2:128>>,
    ?assertEqual(crypto:crypto_one_time(aes_128_ecb, ?KEY, <<3:128>>, true),
                 tuya:session_key(<<"3.4">>, ?KEY, L, R)),
    {C, _} = crypto:crypto_one_time_aead(aes_128_gcm, ?KEY, binary:part(L, 0, 12), <<3:128>>, <<>>, true),
    ?assertEqual(C, tuya:session_key(<<"3.5">>, ?KEY, L, R)).

dps_test() ->
    ?assertEqual({ok, #{<<"1">> => false}}, tuya:dps(<<"{\"protocol\":4,\"data\":{\"dps\":{\"1\":false}}}">>)),
    ?assertEqual(none, tuya:dps(<<"json obj data unvalid">>)),
    ?assertEqual(none, tuya:dps(<<>>)).

%%--------------------------------------------------------------------
%% Against a fake device
%%--------------------------------------------------------------------

query_test_() ->
    [{V, fun() -> ?assertEqual({ok, state()}, with_device(V, fun(Dev) -> tuya:query(Dev#{version => V}) end)) end}
     || V <- [<<"3.3">>, <<"3.4">>, <<"3.5">>]].

set_test_() ->
    [{V, fun() ->
                 ?assertEqual({ok, #{<<"20">> => false}},
                              with_device(V, fun(Dev) -> tuya:set(Dev#{version => V}, #{<<"20">> => false}) end))
         end}
     || V <- [<<"3.3">>, <<"3.4">>, <<"3.5">>]].

%% No version given: the newer ones are refused, 3.3 answers, and is tried
%% first next time.
auto_version_test() ->
    with_device(<<"3.3">>, fun(Dev) ->
                                   ?assertEqual({ok, state()}, tuya:query(Dev)),
                                   ?assertEqual(<<"3.3">>, persistent_term:get({tuya, version, maps:get(host, Dev),
                                                                               maps:get(id, Dev)}))
                           end).

wrong_local_key_test() ->
    with_device(<<"3.4">>, fun(Dev) ->
                                   ?assertMatch({error, _}, tuya:query(Dev#{version => <<"3.4">>,
                                                                           key => <<"fedcba9876543210">>}))
                           end).

state() -> #{<<"20">> => true, <<"21">> => <<"white">>, <<"22">> => 1000}.

with_device(V, Fun) ->
    {ok, L} = gen_tcp:listen(0, [binary, {active, false}, {reuseaddr, true}, {ip, {127, 0, 0, 1}}]),
    {ok, Port} = inet:port(L),
    Server = spawn_link(fun() -> serve(L, V) end),
    Id = integer_to_binary(erlang:unique_integer([positive])),
    try Fun(#{host => "127.0.0.1", port => Port, id => Id, key => ?KEY})
    after
        unlink(Server), exit(Server, kill), gen_tcp:close(L)
    end.

serve(L, V) ->
    {ok, S} = gen_tcp:accept(L),
    try device(S, V) catch _:_ -> ok end,
    gen_tcp:close(S),
    serve(L, V).

device(S, <<"3.3">>) ->
    {ok, F} = frame(S),
    {ok, #{cmd := Cmd, payload := P}} = tuya:decode(<<"3.3">>, ?KEY, F),
    answer(S, <<"3.3">>, ?KEY, Cmd, P);
device(S, V) ->
    {ok, F1} = frame(S),
    {ok, #{cmd := 3, payload := Local}} = tuya:decode(V, ?KEY, F1),
    Remote = crypto:strong_rand_bytes(16),
    ok = gen_tcp:send(S, reply(V, ?KEY, 1, 4, <<Remote/binary, (crypto:mac(hmac, sha256, ?KEY, Local))/binary>>)),
    {ok, F2} = frame(S),
    {ok, #{cmd := 5, payload := Mac}} = tuya:decode(V, ?KEY, F2),
    Mac = crypto:mac(hmac, sha256, ?KEY, Remote),
    Key = tuya:session_key(V, ?KEY, Local, Remote),
    {ok, F3} = frame(S),
    {ok, #{cmd := Cmd, payload := P}} = tuya:decode(V, Key, F3),
    answer(S, V, Key, Cmd, P).

%% One frame, by its length: the handshake's finish and the query arrive
%% together.
frame(S) ->
    case gen_tcp:recv(S, 4, 2000) of
        {ok, <<16#55AA:32>> = P} ->
            {ok, <<_:64, Len:32>> = H} = gen_tcp:recv(S, 12, 2000),
            {ok, B} = gen_tcp:recv(S, Len, 2000),
            {ok, <<P/binary, H/binary, B/binary>>};
        {ok, <<16#6699:32>> = P} ->
            {ok, <<_:80, Len:32>> = H} = gen_tcp:recv(S, 14, 2000),
            {ok, B} = gen_tcp:recv(S, Len + 4, 2000),
            {ok, <<P/binary, H/binary, B/binary>>}
    end.

answer(S, V, Key, Cmd, _P) when Cmd =:= 10; Cmd =:= 16 ->
    gen_tcp:send(S, reply(V, Key, 1, Cmd, json(#{<<"dps">> => state()})));
answer(S, V, Key, Cmd, P) when Cmd =:= 7; Cmd =:= 13 ->
    #{<<"dps">> := D} = case json:decode(P) of
                            #{<<"data">> := Data} -> Data;
                            Top -> Top
                        end,
    ok = gen_tcp:send(S, reply(V, Key, 3, Cmd, <<>>)),
    gen_tcp:send(S, reply(V, Key, 4, 8, json(#{<<"data">> => #{<<"dps">> => D}}))).

%% As a device sends it: with a return code before the payload.
reply(<<"3.3">>, Key, Seq, Cmd, Payload) ->
    Enc = case Payload of
              <<>> -> <<>>;
              _ -> Pad = 16 - byte_size(Payload) rem 16,
                   crypto:crypto_one_time(aes_128_ecb, Key, <<Payload/binary, (binary:copy(<<Pad>>, Pad))/binary>>, true)
          end,
    Body = <<0:32, Enc/binary>>,
    Head = <<16#55AA:32, Seq:32, Cmd:32, (byte_size(Body) + 8):32>>,
    <<Head/binary, Body/binary, (erlang:crc32(<<Head/binary, Body/binary>>)):32, 16#AA55:32>>;
reply(<<"3.4">>, Key, Seq, Cmd, Payload) ->
    Pad = 16 - byte_size(Payload) rem 16,
    Enc = crypto:crypto_one_time(aes_128_ecb, Key, <<Payload/binary, (binary:copy(<<Pad>>, Pad))/binary>>, true),
    Body = <<0:32, Enc/binary>>,
    Head = <<16#55AA:32, Seq:32, Cmd:32, (byte_size(Body) + 36):32>>,
    Mac = crypto:mac(hmac, sha256, Key, <<Head/binary, Body/binary>>),
    <<Head/binary, Body/binary, Mac/binary, 16#AA55:32>>;
reply(<<"3.5">>, Key, Seq, Cmd, Payload) ->
    Plain = <<0:32, Payload/binary>>,
    Iv = crypto:strong_rand_bytes(12),
    Head = <<16#6699:32, 0:16, Seq:32, Cmd:32, (byte_size(Plain) + 28):32>>,
    <<_:4/binary, Aad/binary>> = Head,
    {C, Tag} = crypto:crypto_one_time_aead(aes_128_gcm, Key, Iv, Plain, Aad, true),
    <<Head/binary, Iv/binary, C/binary, Tag/binary, 16#9966:32>>.

json(T) -> iolist_to_binary(json:encode(T)).
