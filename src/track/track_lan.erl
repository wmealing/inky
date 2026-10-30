-module(track_lan).

%% LAN presence: what is on the home network, and is it answering?
%%
%% Each `interval':
%%
%%  1. Sweep. One UDP datagram to the discard port of every address in each
%%     local subnet. Nothing needs to listen: the point is that the kernel
%%     must ARP-resolve each address to send, and ARP can't be firewalled, so
%%     every live host -- including ones that ignore ping -- lands in the ARP
%%     table. One socket, a few hundred sends, no nmap.
%%  2. Ping every address the ARP table now knows (in our subnets), plus any
%%     configured IP, in parallel.
%%  3. A MAC is live if its IP answered, or (Linux) the kernel itself marks
%%     the entry REACHABLE. ARP presence alone is never enough: entries
%%     outlive the device by minutes.
%%  4. Report {lan, up} for each live MAC -- every one if discovery is on for
%%     `lan' (track:discovery/0), else only configured ones -- with a hint of
%%     its IP and reverse-DNS hostname, which discovered devices keep. Also
%%     {lan, up} for configured IP identifiers that answered. Names come from
%%     reverse mDNS (track_mdns -- the device's own name) first, then reverse
%%     DNS (the router's DHCP name) for whatever mDNS didn't answer.
%%
%% {lan, down} is sent only on the up->down edge. track_infer ignores it (a
%% dozing phone stops answering while still in the house), so repeating it
%% would only fill the raw log.
%%
%% If an IP answers but ARP says it belongs to a MAC configured for a
%% *different* device (DHCP handed the address on), the IP reading is dropped
%% rather than credited to the wrong device.
%%
%% The poll runs in a throwaway process under a timeout, the same pattern as
%% inky_sensor_server: a hung `ping' costs one poll, never this server.

-behaviour(gen_server).
-behaviour(track_source).

-export([name/0, enabled/0, start_link/0, stats/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
%% Exported for tests and the shell.
-export([ping/1, parse_arp/2, norm_mac/1, parse_subnet/1, subnet_hosts/1,
         multicast/1, subnets/0]).

-define(DEFAULT_INTERVAL, 60000).
-define(PING_TIMEOUT_MS, 3000).
-define(ARP_SETTLE_MS, 1500).
-define(MDNS_TIMEOUT_MS, 1500).
-define(DNS_TIMEOUT_MS, 2000).
-define(HOSTNAME_TTL_S, 3600).
%% A miss is retried sooner: the device may have been asleep, or its
%% responder slow, on the poll that asked.
-define(HOSTNAME_MISS_TTL_S, 600).
%% Bigger subnets aren't swept automatically; list them in `subnets' to opt in.
-define(MIN_AUTO_PREFIX, 22).
-define(MAX_HOSTS, 4096).

-record(state, {interval,
                up = [],               %% identifiers up at the last poll
                hosts = #{},           %% Mac => {Hostname | none, CheckedAt}
                live = 0,              %% live MACs at the last poll
                swept = 0,             %% addresses swept at the last poll
                polls = 0,
                failures = 0,          %% consecutive failed polls
                last_poll,             %% epoch seconds of last good poll
                last_error,
                skipped = 0}).         %% IP readings dropped for MAC mismatch

name() -> <<"lan">>.

%% On unless explicitly disabled with {lan, false}.
enabled() ->
    track:cfg(lan, []) =/= false.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stats() ->
    try gen_server:call(?MODULE, stats, 5000)
    catch exit:_ -> #{error => not_running}
    end.

init([]) ->
    Interval = proplists:get_value(interval, cfg(), ?DEFAULT_INTERVAL),
    self() ! poll,
    {ok, #state{interval = Interval}}.

handle_call(stats, _From, S) ->
    {reply, #{polls => S#state.polls,
              failures => S#state.failures,
              last_poll => S#state.last_poll,
              last_error => S#state.last_error,
              up => length(S#state.up),
              live => S#state.live,
              swept => S#state.swept,
              skipped => S#state.skipped,
              interval => S#state.interval}, S};
handle_call(_Req, _From, S) ->
    {reply, {error, unknown_request}, S}.

handle_cast(_Msg, S) ->
    {noreply, S}.

handle_info(poll, S) ->
    erlang:send_after(S#state.interval, self(), poll),
    {noreply, apply_poll(run_poll(S#state.interval, S#state.hosts), S)};
handle_info(_Info, S) ->
    {noreply, S}.

terminate(_Reason, _S) ->
    ok.

cfg() ->
    case track:cfg(lan, []) of
        L when is_list(L) -> L;
        _ -> []
    end.

%%--------------------------------------------------------------------
%% Applying a poll
%%--------------------------------------------------------------------

apply_poll({ok, #{up := Up, skipped := Skipped, hosts := Hosts, live := Live, swept := Swept}}, S) ->
    Now = erlang:system_time(second),
    Idents = [I || {I, _Hint} <- Up],
    [emit(I, up, Hint, Now) || {I, Hint} <- Up],
    [emit(I, down, #{}, Now) || I <- S#state.up, not lists:member(I, Idents)],
    S#state{up = Idents, hosts = maps:merge(S#state.hosts, Hosts), live = Live,
            swept = Swept, polls = S#state.polls + 1, failures = 0, last_poll = Now,
            last_error = undefined, skipped = S#state.skipped + Skipped};
apply_poll({error, Reason}, S) ->
    N = S#state.failures + 1,
    N =:= 1 andalso io:format("TRACK_LAN: poll failed: ~p~n", [Reason]),
    S#state{failures = N, last_error = Reason}.

emit(Ident, State, Hint, Now) ->
    track_engine:observe(Ident, {lan, State},
                         #{source => lan, observed_at => Now, hint => Hint}).

run_poll(Interval, Hosts) ->
    Timeout = min(Interval div 2, 30000),
    Parent = self(),
    {Pid, Ref} = spawn_monitor(fun() -> Parent ! {lan_result, self(), poll(Hosts)} end),
    receive
        {lan_result, Pid, Result} ->
            erlang:demonitor(Ref, [flush]),
            Result;
        {'DOWN', Ref, process, Pid, Reason} ->
            {error, {poll_crashed, Reason}}
    after Timeout ->
        exit(Pid, kill),
        erlang:demonitor(Ref, [flush]),
        receive {lan_result, Pid, _} -> ok after 0 -> ok end,
        {error, {timeout, Timeout}}
    end.

%%--------------------------------------------------------------------
%% The poll (runs in the throwaway process)
%%--------------------------------------------------------------------

poll(Hosts) ->
    Subnets = subnets(),
    Swept = sweep(Subnets),
    Swept > 0 andalso timer:sleep(?ARP_SETTLE_MS),
    {IpIdents, MacIdents} = targets(),
    Arp0 = local(arp(), Subnets),
    Ips = lists:usort([Ip || {ip, Ip} <- IpIdents] ++ [Ip || {Ip, _, _} <- Arp0]),
    Answered = ping_all(Ips),
    %% Re-read: the pings refreshed ARP, and resolved configured IPs it lacked.
    Arp = local(arp(), Subnets),
    Live = [{Mac, Ip} || {Ip, Mac, St} <- Arp,
                         St =:= reachable orelse lists:member(Ip, Answered)],
    Discover = lists:member(lan, maps:get(sources, track:discovery())),
    Reported = [L || {Mac, _} = L <- Live, Discover orelse lists:member({mac, Mac}, MacIdents)],
    NewHosts = hostnames([L || {Mac, _} = L <- Reported, stale_host(Mac, Hosts)], Subnets),
    AllHosts = maps:merge(Hosts, NewHosts),
    MacUp = [{{mac, Mac}, hint(Ip, maps:get(Mac, AllHosts, undefined))} || {Mac, Ip} <- Reported],
    {IpUp, Skipped} = ip_idents_up(IpIdents, Answered, Arp),
    {ok, #{up => lists:ukeysort(1, MacUp ++ IpUp), skipped => Skipped,
           hosts => NewHosts, live => length(Live), swept => Swept}}.

hint(Ip, {Host, _}) when is_binary(Host) -> #{ip => Ip, hostname => Host};
hint(Ip, _) -> #{ip => Ip}.

ip_idents_up(IpIdents, Answered, Arp) ->
    Owners = owners(),
    lists:foldl(
      fun({ip, Ip} = I, {Acc, Sk}) ->
              case lists:member(Ip, Answered) of
                  false -> {Acc, Sk};
                  true ->
                      case wrong_device(I, Ip, Arp, Owners) of
                          true -> {Acc, Sk + 1};
                          false -> {[{I, #{}} | Acc], Sk}
                      end
              end
      end, {[], 0}, IpIdents).

%% Configured identifiers this source can check.
targets() ->
    Idents = [K || {track_ident, K, _} <- catch_all(track_ident)],
    {[I || {ip, _} = I <- Idents], [I || {mac, _} = I <- Idents]}.

owners() ->
    maps:from_list([{K, D} || {track_ident, K, D} <- catch_all(track_ident)]).

wrong_device(IpIdent, Ip, Arp, Owners) ->
    case lists:keyfind(Ip, 1, Arp) of
        {Ip, Mac, _} ->
            case {maps:find({mac, Mac}, Owners), maps:find(IpIdent, Owners)} of
                {{ok, A}, {ok, B}} when A =/= B -> true;
                _ -> false
            end;
        false ->
            false
    end.

%%--------------------------------------------------------------------
%% Sweep
%%--------------------------------------------------------------------

%% -> number of addresses sent to. Send errors are expected (hosts that
%% don't exist) and ignored; the ARP table is the result, not the replies.
sweep([]) -> 0;
sweep(Subnets) ->
    case gen_udp:open(0, [binary]) of
        {ok, Sock} ->
            Hosts = lists:usort(lists:flatmap(fun subnet_hosts/1, Subnets)) -- own_addrs(),
            [try gen_udp:send(Sock, H, 9, <<0>>) catch _:_ -> ok end || H <- Hosts],
            gen_udp:close(Sock),
            length(Hosts);
        {error, _} ->
            0
    end.

%% [{NetworkAddr, PrefixBits}] to sweep: the `subnets' config if given (as
%% "192.168.1.0/24" strings), else every up, non-loopback IPv4 interface's
%% subnet, skipping ones bigger than /?MIN_AUTO_PREFIX and link-local.
subnets() ->
    case proplists:get_value(subnets, cfg(), auto) of
        auto -> auto_subnets();
        none -> [];
        List when is_list(List) ->
            [N || S <- List, {ok, N} <- [parse_subnet(S)]]
    end.

auto_subnets() ->
    case inet:getifaddrs() of
        {ok, Ifs} ->
            lists:usort([network(Addr, Bits)
                         || {_Name, Opts} <- Ifs,
                            usable(proplists:get_value(flags, Opts, [])),
                            {Addr, Mask} <- v4_pairs(Opts),
                            Bits <- [mask_bits(Mask)],
                            Bits >= ?MIN_AUTO_PREFIX, Bits < 31,
                            element(1, Addr) =/= 127,
                            {element(1, Addr), element(2, Addr)} =/= {169, 254}]);
        _ ->
            []
    end.

usable(Flags) ->
    lists:member(up, Flags) andalso lists:member(running, Flags)
        andalso not lists:member(loopback, Flags).

%% getifaddrs lists each address followed by its own netmask; pair them in
%% order rather than crossing every address with every mask.
v4_pairs([{addr, {_, _, _, _} = A}, {netmask, {_, _, _, _} = M} | Rest]) -> [{A, M} | v4_pairs(Rest)];
v4_pairs([_ | Rest]) -> v4_pairs(Rest);
v4_pairs([]) -> [].

own_addrs() ->
    case inet:getifaddrs() of
        {ok, Ifs} -> [A || {_, Opts} <- Ifs, {addr, {_, _, _, _} = A} <- Opts];
        _ -> []
    end.

parse_subnet(S) ->
    try
        [A, B] = string:split(to_list(S), "/"),
        {ok, Addr} = inet:parse_ipv4strict_address(A),
        Bits = list_to_integer(B),
        true = Bits >= 16 andalso Bits =< 30,
        {ok, network(Addr, Bits)}
    catch
        _:_ -> {error, {bad_subnet, S}}
    end.

%% Every host address in the subnet (not the network or broadcast address),
%% capped at ?MAX_HOSTS.
subnet_hosts({Net, Bits}) ->
    Base = ip_int(Net),
    Size = 1 bsl (32 - Bits),
    [int_ip(Base + N) || N <- lists:seq(1, min(Size - 2, ?MAX_HOSTS))].

network(Addr, Bits) ->
    Mask = (16#FFFFFFFF bsl (32 - Bits)) band 16#FFFFFFFF,
    {int_ip(ip_int(Addr) band Mask), Bits}.

mask_bits(Mask) ->
    length([1 || <<1:1>> <= <<(ip_int(Mask)):32>>]).

ip_int({A, B, C, D}) -> (A bsl 24) bor (B bsl 16) bor (C bsl 8) bor D.
int_ip(N) -> {(N bsr 24) band 255, (N bsr 16) band 255, (N bsr 8) band 255, N band 255}.

in_subnets(_IpBin, []) -> true;   %% no sweep configured: don't filter
in_subnets(IpBin, Subnets) ->
    case inet:parse_ipv4strict_address(binary_to_list(IpBin)) of
        {ok, Addr} -> lists:any(fun({Net, Bits}) -> network(Addr, Bits) =:= {Net, Bits} end, Subnets);
        _ -> false
    end.

%% ARP entries worth anything: in a swept subnet, unicast MAC, and not this
%% machine itself (macOS lists its own addresses as permanent entries).
local(Arp, Subnets) ->
    Own = [list_to_binary(inet:ntoa(A)) || A <- own_addrs()],
    [E || {Ip, Mac, _} = E <- Arp, in_subnets(Ip, Subnets), not multicast(Mac),
          not lists:member(Ip, Own)].

%% Group/broadcast MACs (01:00:5e:.., 33:33:.., ff:ff:..) have the low bit
%% of the first octet set. macOS lists them for mDNS and broadcast entries.
multicast(<<A, B, $:, _/binary>>) ->
    (list_to_integer([A, B], 16) band 1) =:= 1;
multicast(_) ->
    true.

%%--------------------------------------------------------------------
%% Ping
%%--------------------------------------------------------------------

ping_all(Ips) ->
    Parent = self(),
    Refs = [begin
                Ref = make_ref(),
                spawn_link(fun() -> Parent ! {Ref, Ip, ping(Ip)} end),
                Ref
            end || Ip <- Ips],
    collect(Refs, [], erlang:monotonic_time(millisecond) + ?PING_TIMEOUT_MS).

%% One deadline for the whole batch, not one timeout per ping: the pings run
%% in parallel, so the poll should take as long as the slowest, not the sum.
collect([], Acc, _Deadline) -> Acc;
collect([Ref | Rest], Acc, Deadline) ->
    Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
    receive
        {Ref, Ip, true} -> collect(Rest, [Ip | Acc], Deadline);
        {Ref, _Ip, false} -> collect(Rest, Acc, Deadline)
    after Left ->
        collect(Rest, Acc, Deadline)
    end.

%% The address is re-rendered by inet:ntoa/1 after parsing, so nothing from
%% config or the ARP table reaches the shell unparsed.
ping(IpBin) ->
    case inet:parse_ipv4strict_address(binary_to_list(IpBin)) of
        {ok, Addr} ->
            Wait = case os:type() of
                       {unix, darwin} -> "-W 1000";   %% milliseconds on macOS
                       _ -> "-W 1"                    %% seconds on Linux
                   end,
            Cmd = "ping -c 1 " ++ Wait ++ " " ++ inet:ntoa(Addr) ++ " >/dev/null 2>&1 && echo up",
            string:trim(os:cmd(Cmd)) =:= "up";
        _ ->
            false
    end.

%%--------------------------------------------------------------------
%% Hostnames
%%--------------------------------------------------------------------

stale_host(Mac, Hosts) ->
    Age = fun(At) -> erlang:system_time(second) - At end,
    case maps:find(Mac, Hosts) of
        {ok, {none, At}} -> Age(At) > ?HOSTNAME_MISS_TTL_S;
        {ok, {_, At}} -> Age(At) > ?HOSTNAME_TTL_S;
        error -> true
    end.

%% #{Mac => {Hostname | none, CheckedAt}} for each {Mac, Ip}. Reverse mDNS
%% first, asked from each of our addresses in the swept subnets; reverse DNS
%% in parallel under one deadline for the rest. A miss is cached too (as
%% `none'), so it isn't retried every poll.
hostnames([], _Subnets) -> #{};
hostnames(Pairs, Subnets) ->
    Now = erlang:system_time(second),
    Ifs = case [A || A <- own_addrs(), in_subnets(list_to_binary(inet:ntoa(A)), Subnets)] of
              [] -> [default];
              Own -> Own
          end,
    Addrs = [{Mac, Ip, A} || {Mac, Ip} <- Pairs,
                             {ok, A} <- [inet:parse_ipv4strict_address(binary_to_list(Ip))]],
    Mdns = track_mdns:reverse([A || {_, _, A} <- Addrs], ?MDNS_TIMEOUT_MS, Ifs),
    Missed = [{Mac, Ip} || {Mac, Ip, A} <- Addrs, not maps:is_key(A, Mdns)],
    Dns = dns_names(Missed),
    maps:from_list([{Mac, {maps:get(A, Mdns, maps:get(Mac, Dns, none)), Now}}
                    || {Mac, _Ip, A} <- Addrs]).

%% Home routers often answer reverse DNS with the DHCP client name
%% ("pixel-7.lan").
dns_names([]) -> #{};
dns_names(Pairs) ->
    Parent = self(),
    Refs = [begin
                Ref = make_ref(),
                spawn_link(fun() -> Parent ! {Ref, Mac, lookup(Ip)} end),
                {Ref, Mac}
            end || {Mac, Ip} <- Pairs],
    Deadline = erlang:monotonic_time(millisecond) + ?DNS_TIMEOUT_MS,
    maps:from_list([{Mac, H} || {Ref, Mac} <- Refs, H <- [host_reply(Ref, Deadline)], H =/= none]).

host_reply(Ref, Deadline) ->
    Left = max(0, Deadline - erlang:monotonic_time(millisecond)),
    receive {Ref, _Mac, H} -> H after Left -> none end.

lookup(IpBin) ->
    case inet:parse_ipv4strict_address(binary_to_list(IpBin)) of
        {ok, Addr} ->
            case inet:gethostbyaddr(Addr) of
                {ok, {hostent, Name, _, _, _, _}} when is_list(Name) -> list_to_binary(Name);
                _ -> none
            end;
        _ -> none
    end.

%%--------------------------------------------------------------------
%% ARP
%%--------------------------------------------------------------------

%% [{IpBin, MacBin, reachable | stale}] for complete entries only.
arp() ->
    case os:type() of
        {unix, darwin} -> parse_arp(darwin, os:cmd("arp -an"));
        {unix, _} -> parse_arp(linux, os:cmd("ip -4 neigh show"));
        _ -> []
    end.

%% macOS: "? (192.168.1.20) at a:41:15:3d:ae:54 on en0 ifscope [ethernet]"
%%        (no reachability state, so every entry is `stale': ping decides)
%% Linux: "192.168.1.20 dev wlan0 lladdr 0a:41:15:3d:ae:54 REACHABLE"
parse_arp(darwin, Out) ->
    [{list_to_binary(Ip), norm_mac(Mac), stale}
     || Line <- string:split(Out, "\n", all),
        {match, [Ip, Mac]} <- [re:run(Line, "\\(([0-9.]+)\\) at ([0-9a-fA-F:]+) ",
                                      [{capture, all_but_first, list}])]];
parse_arp(linux, Out) ->
    [{list_to_binary(Ip), norm_mac(Mac), linux_state(St)}
     || Line <- string:split(Out, "\n", all),
        {match, [Ip, Mac, St]} <- [re:run(Line, "^([0-9.]+) .*lladdr ([0-9a-fA-F:]+).* ([A-Z]+)\\s*$",
                                          [{capture, all_but_first, list}])],
        St =/= "FAILED", St =/= "INCOMPLETE"].

linux_state("REACHABLE") -> reachable;
linux_state(_) -> stale.

%% macOS drops leading zeros ("a:41:..."); pad each octet back to two digits
%% so it matches the canonical form track:norm_ident/1 produces from config.
norm_mac(Mac) ->
    Octets = string:split(string:lowercase(Mac), ":", all),
    list_to_binary(lists:join(":", [string:right(O, 2, $0) || O <- Octets])).

catch_all(Table) ->
    try mnesia:dirty_match_object(Table, mnesia:table_info(Table, wild_pattern))
    catch _:_ -> []
    end.

to_list(B) when is_binary(B) -> binary_to_list(B);
to_list(L) when is_list(L) -> L.
