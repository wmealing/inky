-module(track_mdns).

%% Reverse mDNS: "who is 192.168.1.20?" asked of the local link, answered by
%% the device itself ("Wades-iPhone.local"). Plain Erlang over UDP multicast,
%% no avahi, no dns-sd binary.
%%
%% Uses RFC 6762 section 6.7 "legacy unicast" queries: sent from an ordinary
%% ephemeral port to 224.0.0.251:5353, which obliges responders to reply by
%% unicast straight back to that port. So there is no need to bind 5353
%% (mDNSResponder/avahi already own it) or to join the multicast group.
%%
%% Who answers: Apple devices, Macs, Linux boxes running avahi, Chromecasts,
%% most printers and smart speakers. Android phones generally don't. Sleeping
%% Apple devices are often answered for by a Bonjour sleep proxy (an Apple TV
%% or HomePod), which is fine -- the name is what we want.
%%
%% Packets are built and parsed here with binary matching rather than OTP's
%% inet_dns, which is internal and undocumented.

-export([reverse/2, reverse/3]).
%% Exported for tests.
-export([query_packet/2, parse_reply/1, ptr_name/1]).

-define(GROUP, {224, 0, 0, 251}).
-define(PORT, 5353).
-define(TYPE_PTR, 12).
-define(CLASS_IN, 1).
-define(MAX_JUMPS, 16).

%% #{IpTuple => <<"Hostname.local">>} for every address that answered within
%% Timeout ms. Queries go out on the default multicast interface.
-spec reverse([inet:ip4_address()], non_neg_integer()) -> #{inet:ip4_address() => binary()}.
reverse(Ips, Timeout) ->
    reverse(Ips, Timeout, [default]).

%% Ifs: local IPv4 addresses to send from, one socket each, so a multi-homed
%% host asks on every LAN it's on. `default' lets the OS choose.
reverse([], _Timeout, _Ifs) ->
    #{};
reverse(Ips, Timeout, Ifs) ->
    Socks = [S || If <- Ifs, {ok, S} <- [open(If)]],
    %% One question per packet: small, and each reply maps straight back.
    Wanted = maps:from_list([{string:lowercase(ptr_name(Ip)), Ip} || Ip <- Ips]),
    lists:foreach(
      fun({N, Ip}) ->
              Pkt = query_packet(N band 16#FFFF, ptr_name(Ip)),
              [gen_udp:send(S, ?GROUP, ?PORT, Pkt) || S <- Socks]
      end, lists:zip(lists:seq(1, length(Ips)), Ips)),
    Found = collect(Wanted, #{}, erlang:monotonic_time(millisecond) + Timeout),
    [gen_udp:close(S) || S <- Socks],
    Found.

open(default) ->
    gen_udp:open(0, [binary, {active, true}, {multicast_ttl, 255}]);
open(IfAddr) ->
    gen_udp:open(0, [binary, {active, true}, {multicast_ttl, 255},
                     {multicast_if, IfAddr}, {ip, IfAddr}]).

collect(Wanted, Found, _Deadline) when map_size(Found) =:= map_size(Wanted) ->
    flush(), Found;
collect(Wanted, Found, Deadline) ->
    Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
    receive
        {udp, _Sock, _From, _Port, Pkt} ->
            New = maps:from_list([{Ip, Target}
                                  || {Name, Target} <- parse_reply(Pkt),
                                     {ok, Ip} <- [maps:find(Name, Wanted)]]),
            collect(Wanted, maps:merge(Found, New), Deadline)
    after Left ->
        Found
    end.

%% Everything answered early: don't leave stray replies (duplicates from
%% several responders, or a sleep proxy) in the caller's mailbox.
flush() ->
    receive {udp, _, _, _, _} -> flush() after 0 -> ok end.

%%--------------------------------------------------------------------
%% Wire format (RFC 1035 section 4, RFC 6762)
%%--------------------------------------------------------------------

%% <<"20.1.168.192.in-addr.arpa">>
ptr_name({A, B, C, D}) ->
    iolist_to_binary(io_lib:format("~b.~b.~b.~b.in-addr.arpa", [D, C, B, A])).

query_packet(Id, Name) ->
    Labels = << <<(byte_size(L)), L/binary>> || L <- binary:split(Name, <<".">>, [global]) >>,
    %% ID, flags 0 (standard query), 1 question, 0 answer/authority/additional.
    <<Id:16, 0:16, 1:16, 0:16, 0:16, 0:16, Labels/binary, 0, ?TYPE_PTR:16, ?CLASS_IN:16>>.

%% [{LowercasedOwnerName, TargetName}] for every PTR record in a response,
%% answers and additionals alike, trailing dot removed. Anything malformed
%% yields []: this parses whatever arrives on the socket.
parse_reply(<<_Id:16, Flags:16, QD:16, AN:16, NS:16, AR:16, _/binary>> = Pkt)
  when Flags band 16#8000 =/= 0 ->
    try
        Off = skip_questions(Pkt, 12, QD),
        {Records, _} = records(Pkt, Off, AN + NS + AR, []),
        [{string:lowercase(join(Owner)), join(Target)} || {Owner, ?TYPE_PTR, Target} <- Records]
    catch
        _:_ -> []
    end;
parse_reply(_) ->
    [].

skip_questions(_Pkt, Off, 0) -> Off;
skip_questions(Pkt, Off, N) ->
    {_Name, Next} = name(Pkt, Off, 0),
    skip_questions(Pkt, Next + 4, N - 1).   %% QTYPE, QCLASS

records(_Pkt, Off, 0, Acc) ->
    {lists:reverse(Acc), Off};
records(Pkt, Off, N, Acc) ->
    {Owner, Next} = name(Pkt, Off, 0),
    <<_:Next/binary, Type:16, _Class:16, _Ttl:32, Len:16, _/binary>> = Pkt,
    Data = Next + 10,
    Rec = case Type of
              ?TYPE_PTR -> {Target, _} = name(Pkt, Data, 0), {Owner, Type, Target};
              _ -> {Owner, Type, skip}
          end,
    records(Pkt, Data + Len, N - 1, [Rec | Acc]).

%% A domain name at Off -> {[Label], OffsetAfterName}. Follows compression
%% pointers, bounded, so a crafted packet can't loop us forever.
name(_Pkt, _Off, Jumps) when Jumps > ?MAX_JUMPS ->
    error(compression_loop);
name(Pkt, Off, Jumps) ->
    case Pkt of
        <<_:Off/binary, 0, _/binary>> ->
            {[], Off + 1};
        <<_:Off/binary, 3:2, Ptr:14, _/binary>> ->
            {Labels, _} = name(Pkt, Ptr, Jumps + 1),
            {Labels, Off + 2};
        <<_:Off/binary, 0:2, Len:6, Label:Len/binary, _/binary>> ->
            {Rest, Next} = name(Pkt, Off + 1 + Len, Jumps),
            {[Label | Rest], Next}
    end.

join(Labels) -> iolist_to_binary(lists:join(<<".">>, Labels)).
