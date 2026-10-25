-module(samsung_coap_tests).

%% CoAP wire format: that we build the bytes RFC 7252 describes, and read
%% our own and a hand-written message back.

-include_lib("eunit/include/eunit.hrl").

%% A CON GET for /oic/res with no token: the header (ver 1, CON, GET),
%% then two Uri-Path options "oic" and "res" (delta 11 then 0).
encode_get_test() ->
    Bin = samsung_coap:request(1, #{path => [<<"oic">>, <<"res">>]}),
    <<1:2, 0:2, 4:4, 1:8, _Mid:16, _Token:4/binary, Opts/binary>> = Bin,
    ?assertEqual(<<16#B3, "oic", 16#03, "res">>, Opts).

%% Accept (option 17, delta 6 after the last Uri-Path) carries a 2-byte uint.
accept_option_test() ->
    Bin = samsung_coap:request(1, #{path => [<<"a">>], accept => 10000}),
    <<_:8/binary, 16#B1, "a", 16#62, 10000:16>> = Bin,
    ?assert(true).

%% A long path segment (>12 bytes) forces the 13-ext length encoding.
long_segment_test() ->
    Seg = <<"abcdefghijklmnop">>,  %% 16 bytes
    Bin = samsung_coap:request(1, #{path => [Seg]}),
    <<_:8/binary, 16#BD, (16 - 13):8, Seg:16/binary>> = Bin,
    ?assert(true).

%% Decode a 2.05 Content response with a token and a CBOR-ish payload.
decode_response_test() ->
    Msg = <<1:2, 2:2, 2:4, 2:3, 5:5, 16#AB, 16#CD, "tk", 16#FF, 1, 2, 3>>,
    R = samsung_coap:decode(Msg),
    ?assertMatch(#{type := 2, code := {2, 5}, mid := 16#ABCD,
                   token := <<"tk">>, payload := <<1, 2, 3>>}, R).

roundtrip_test() ->
    Msg = #{type => 0, code => 1, mid => 4321, token => <<1, 2, 3, 4>>,
            options => [{11, <<"oic">>}, {11, <<"sec">>}, {11, <<"doxm">>}, {17, <<16#27, 16#10>>}],
            payload => <<>>},
    Decoded = samsung_coap:decode(samsung_coap:encode(Msg)),
    ?assertEqual({0, 1}, map_get(code, Decoded)),
    ?assertEqual(4321, map_get(mid, Decoded)),
    ?assertEqual(<<1, 2, 3, 4>>, map_get(token, Decoded)),
    ?assertEqual([{11, <<"oic">>}, {11, <<"sec">>}, {11, <<"doxm">>}, {17, <<16#27, 16#10>>}],
                 map_get(options, Decoded)).

%% The doxm field erl_cbor hands back, and the sct bit test diagnose/1 uses.
cbor_doxm_test() ->
    Payload = iolist_to_binary(erl_cbor:encode(#{<<"sct">> => 9, <<"owned">> => true,
                                                 <<"deviceuuid">> => <<"abc">>})),
    {ok, #{<<"sct">> := Sct}, _} = erl_cbor:decode(Payload),
    ?assertEqual(9, Sct),
    ?assert(Sct band 8 =/= 0),   %% certificate offered
    ?assert(Sct band 1 =/= 0).   %% PSK offered

%% Block2 (RFC 7959): request carries the next block number + size, and we
%% parse the server's Block2 to know whether more blocks follow.
block2_request_test() ->
    %% Block 2, SZX 6 (1024): value = (2 bsl 4) bor 6 = 38 = 0x26.
    Bin = samsung_coap:request(1, #{path => [<<"oic">>, <<"res">>]}, [{23, <<16#26>>}]),
    R = samsung_coap:decode(Bin),
    ?assertEqual({23, <<16#26>>}, lists:keyfind(23, 1, map_get(options, R))).

block2_roundtrip_test() ->
    %% A response whose Block2 says block 0, more-to-come, SZX 6.
    V = (0 bsl 4) bor (1 bsl 3) bor 6,   %% = 14
    Msg = #{type => 2, code => 69, mid => 1, token => <<>>,
            options => [{23, <<V>>}], payload => <<"half">>},
    #{options := Opts, payload := P} = samsung_coap:decode(samsung_coap:encode(Msg)),
    ?assertEqual(<<"half">>, P),
    {23, OptVal} = lists:keyfind(23, 1, Opts),
    W = binary:decode_unsigned(OptVal),
    ?assertEqual(0, W bsr 4),          %% block number
    ?assertEqual(1, (W bsr 3) band 1), %% more
    ?assertEqual(6, W band 7).         %% SZX -> 1024-byte blocks
