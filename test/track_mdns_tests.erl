-module(track_mdns_tests).

%% The wire format half of track_mdns. Replies arrive from anything on the
%% LAN, so the parser is tested as much for what it refuses as what it reads.

-include_lib("eunit/include/eunit.hrl").

labels(Name) ->
    << <<(byte_size(L)), L/binary>> || L <- binary:split(Name, <<".">>, [global]) >>.

rr_ptr(OwnerBin, TargetBin) ->
    <<OwnerBin/binary, 12:16, 16#8001:16, 120:32, (byte_size(TargetBin)):16, TargetBin/binary>>.

ptr_name_test() ->
    ?assertEqual(<<"20.1.168.192.in-addr.arpa">>, track_mdns:ptr_name({192, 168, 1, 20})).

query_packet_test() ->
    Pkt = track_mdns:query_packet(7, <<"20.1.168.192.in-addr.arpa">>),
    <<7:16, 0:16, 1:16, 0:16, 0:16, 0:16, Rest/binary>> = Pkt,
    Labels = labels(<<"20.1.168.192.in-addr.arpa">>),
    ?assertEqual(<<Labels/binary, 0, 12:16, 1:16>>, Rest).

simple_reply_test() ->
    Owner = <<(labels(<<"20.1.168.192.in-addr.arpa">>))/binary, 0>>,
    Target = <<(labels(<<"Wades-iPhone.local">>))/binary, 0>>,
    Pkt = <<0:16, 16#8400:16, 0:16, 1:16, 0:16, 0:16, (rr_ptr(Owner, Target))/binary>>,
    ?assertEqual([{<<"20.1.168.192.in-addr.arpa">>, <<"Wades-iPhone.local">>}],
                 track_mdns:parse_reply(Pkt)).

compressed_reply_with_question_echo_test() ->
    %% Question echoed at offset 12, answer owner is a pointer to it (0xC00C),
    %% target's "local" is a pointer into an earlier record's data -- the
    %% shape real responders send.
    Q = <<(labels(<<"20.1.168.192.in-addr.arpa">>))/binary, 0>>,
    Header = <<0:16, 16#8400:16, 1:16, 2:16, 0:16, 0:16>>,
    First = rr_ptr(<<16#C00C:16>>, <<(labels(<<"TV.local">>))/binary, 0>>),
    %% Offset of "local" inside First's rdata: header(12) + Q + 4 (qtype/qclass)
    %% + owner ptr(2) + type/class/ttl/len(10) + "\2TV"(3).
    LocalOff = 12 + byte_size(Q) + 4 + 2 + 10 + 3,
    Second = rr_ptr(<<16#C00C:16>>, <<4, "Lamp", 3:2, LocalOff:14>>),
    Pkt = <<Header/binary, Q/binary, 12:16, 1:16, First/binary, Second/binary>>,
    ?assertEqual([{<<"20.1.168.192.in-addr.arpa">>, <<"TV.local">>},
                  {<<"20.1.168.192.in-addr.arpa">>, <<"Lamp.local">>}],
                 track_mdns:parse_reply(Pkt)).

owner_name_is_lowercased_test() ->
    Owner = <<(labels(<<"20.1.168.192.IN-ADDR.ARPA">>))/binary, 0>>,
    Target = <<(labels(<<"Box.local">>))/binary, 0>>,
    Pkt = <<0:16, 16#8400:16, 0:16, 1:16, 0:16, 0:16, (rr_ptr(Owner, Target))/binary>>,
    ?assertMatch([{<<"20.1.168.192.in-addr.arpa">>, <<"Box.local">>}], track_mdns:parse_reply(Pkt)).

non_ptr_records_skipped_test() ->
    Owner = <<(labels(<<"Box.local">>))/binary, 0>>,
    A = <<Owner/binary, 1:16, 1:16, 120:32, 4:16, 192, 168, 1, 20>>,
    Pkt = <<0:16, 16#8400:16, 0:16, 1:16, 0:16, 0:16, A/binary>>,
    ?assertEqual([], track_mdns:parse_reply(Pkt)).

queries_are_not_replies_test() ->
    %% Another host's query (QR bit clear) must not be read as an answer.
    ?assertEqual([], track_mdns:parse_reply(track_mdns:query_packet(1, <<"20.1.168.192.in-addr.arpa">>))).

compression_loop_rejected_test() ->
    %% Owner name is a pointer to itself.
    Pkt = <<0:16, 16#8400:16, 0:16, 1:16, 0:16, 0:16, 16#C00C:16, 12:16, 1:16, 0:32, 0:16>>,
    ?assertEqual([], track_mdns:parse_reply(Pkt)).

truncated_and_garbage_rejected_test() ->
    Owner = <<(labels(<<"20.1.168.192.in-addr.arpa">>))/binary, 0>>,
    Full = <<0:16, 16#8400:16, 0:16, 1:16, 0:16, 0:16,
             (rr_ptr(Owner, <<(labels(<<"X.local">>))/binary, 0>>))/binary>>,
    ?assertEqual([], track_mdns:parse_reply(binary:part(Full, 0, byte_size(Full) - 3))),
    ?assertEqual([], track_mdns:parse_reply(<<"hello">>)),
    ?assertEqual([], track_mdns:parse_reply(<<>>)),
    ?assertEqual([], track_mdns:parse_reply(crypto:strong_rand_bytes(300))).
