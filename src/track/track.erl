-module(track).

%% Front door for the tracking subsystem: the shell- and code-facing API, plus
%% the shared helpers every source needs (config, identifier normalisation,
%% validation). See tracking-plan.md for the design.
%%
%%   track:observe({mac, <<"aa:bb:cc:dd:ee:ff">>}, {lan, up}).
%%   track:where().                      %% print every device's presence
%%
%% observe/2,3 sends to track_inbox (track_erl) -- exactly the message a
%% remote node would send -- so local code, the shell and other BEAM nodes
%% all go through the same validation.

-include("track.hrl").

-export([address/1, probe_online/2]).
-export([observe/2, observe/3, where/0, forget/1, last_seen/1, label/1, private_mac/1,
         stale_unnamed/4,
         cfg/1, cfg/2, timing/0, data_dir/0, discovery/0,
         norm_ident/1, validate_ident/1, validate_obs/1,
         subject_status/1]).
-export([name_match/2]).

-define(MAX_BIN, 256).

%%--------------------------------------------------------------------
%% API
%%--------------------------------------------------------------------

-spec observe(term(), tuple()) -> ok.
observe(Ident, Obs) ->
    send({observe, Ident, Obs, #{from => node()}}).

%% ObservedAt in epoch seconds, for sources that timestamp their own data.
-spec observe(term(), tuple(), integer()) -> ok.
observe(Ident, Obs, ObservedAt) ->
    send({observe, Ident, Obs, #{from => node(), observed_at => ObservedAt}}).

send(Msg) ->
    case whereis(track_inbox) of
        undefined -> {error, track_inbox_not_running};
        Pid -> Pid ! Msg, ok
    end.

%% Shell helper: one line per device.
where() ->
    Now = erlang:system_time(second),
    lists:foreach(
      fun(#track_presence{device = D, macro = M, room = R, confidence = C} = P) ->
              Name = case track_store:device(D) of
                         #track_device{name = N} -> N;
                         undefined -> <<"(removed)">>
                     end,
              io:format("~-20s ~-18s ~-14s ~-12s ~-5s seen ~s~n",
                        [label(D), Name, fmt(M), fmt(R), C, age(Now, last_seen(P))])
      end, track_store:presences()).

%% Remove a discovered device; see track_store:forget/1.
forget(Id) ->
    track_store:forget(Id).

%% How well a name typed in chat fits any of a device's names: exact, part
%% (it appears in the name), words (each typed word starts a word of the
%% name, any order) or nomatch, best first. A part anywhere ranks with one
%% at the start, so "samsung" is ambiguous between "Samsung-Dryer" and
%% "[TV] Samsung The Frame" rather than quietly picking the dryer. Case, a trailing ellipsis (a name copied from
%% /devices, cut to fit) and the separators in hostnames (_ - . :) are
%% ignored, so "samsung galaxy…", "Galaxy Tab" and "galaxy-tab" all
%% find "Samsung Galaxy Tab A". Callers take the best rank any device
%% reaches, so a whole name always beats a part of another.
-spec name_match(binary(), [binary()]) -> exact | part | words | nomatch.
name_match(Query, Names) ->
    case norm_name(Query) of
        <<>> -> nomatch;
        Q ->
            Ns = [norm_name(N) || N <- Names],
            Ranks = [name_rank(Q, N) || N <- Ns, N =/= <<>>],
            hd([R || R <- [exact, part, words], lists:member(R, Ranks)]
               ++ [nomatch])
    end.

name_rank(Q, Q) -> exact;
name_rank(Q, N) ->
    case binary:match(N, Q) of
        {_, _} -> part;
        nomatch ->
            Words = binary:split(N, <<" ">>, [global]),
            All = lists:all(fun(W) -> lists:any(fun(NW) -> string:prefix(NW, W) =/= nomatch end,
                                                Words)
                            end, binary:split(Q, <<" ">>, [global])),
            case All of
                true -> words;
                false -> nomatch
            end
    end.

norm_name(B) ->
    L = string:lowercase(unicode:characters_to_binary(B)),
    Cut = re:replace(L, "(\x{2026}|\\.\\.\\.)\\s*$", "", [unicode, {return, binary}]),
    S = re:replace(Cut, "[\\s_.:-]+", " ", [global, unicode, {return, binary}]),
    string:trim(S).

%% A MAC with the locally-administered bit set is randomised: what phones,
%% tablets and laptops use per Wi-Fi network for privacy. Fixed hardware
%% (routers, TVs, plugs) has a vendor-assigned one.
private_mac({mac, M}) -> private_mac(M);
private_mac(<<_, B, $:, _/binary>>) ->
    (list_to_integer([B], 16) band 2) =:= 2;
private_mac(_) -> false.

%% Printable form of any device id: configured ids are atoms, discovered ones
%% are their identifier.
label(A) when is_atom(A) -> atom_to_binary(A);
label({mac, M}) -> M;
label({ip, I}) -> I;
label({ble, B}) -> <<"ble:", B/binary>>;
label({bt, M}) -> <<"bt:", M/binary>>;
label({ha, E}) -> E;
label({owntracks, U, D}) -> <<"owntracks:", U/binary, "/", D/binary>>;
label(Other) -> iolist_to_binary(io_lib:format("~p", [Other])).

%% Should a device be forgotten for going unseen? Only a discovered one
%% nobody owns that still goes by its identifier (no hostname, no Bluetooth
%% name, never named in chat): "bt:00:1d:a5:..." is noise once it's gone,
%% while a named or owned device is someone's. Seen is track:last_seen/1
%% (undefined: never seen, so it counts from first_seen).
-spec stale_unnamed(#track_device{}, integer() | undefined, integer(), pos_integer()) -> boolean().
stale_unnamed(#track_device{origin = discovered, subject = undefined, id = Id, name = Name,
                            meta = Meta}, Seen, Now, After) ->
    Since = case Seen of
                undefined -> maps:get(first_seen, Meta, Now);
                T -> T
            end,
    Name =:= label(Id) andalso Now - Since >= After;
stale_unnamed(_, _, _, _) ->
    false.

%% The persisted last_seen is deliberately written at most once a minute
%% (track_engine:maybe_persist/2), so for display take the newest live
%% evidence too.
last_seen(#track_presence{device = D, last_seen = Stored}) ->
    Live = [Ts || {K, Ts, _} <- track_engine:evidence(D), K =/= prior],
    case [T || T <- [Stored | Live], is_integer(T)] of
        [] -> undefined;
        Ts -> lists:max(Ts)
    end.

fmt(undefined) -> "-";
fmt({zone, Z}) -> ["zone:", Z];
fmt(A) when is_atom(A) -> atom_to_list(A);
fmt(B) when is_binary(B) -> B.

age(_Now, undefined) -> "never";
age(Now, T) -> [inky_fmt:duration(Now - T), " ago"].

%%--------------------------------------------------------------------
%% Config
%%--------------------------------------------------------------------

%% A section of the `track' app env (a proplist), e.g. cfg(lan).
cfg(Section) ->
    cfg(Section, undefined).

cfg(Section, Default) ->
    inky_env:get([track, Section], Default).

%% Inference tunables: track_infer:defaults/0 overlaid with sys.config, plus
%% the configured zones in the shape track_infer wants. Re-read on every call
%% so application:set_env/3 retunes a running system.
timing() ->
    Overrides = maps:from_list([{K, V} || {K, V} <- cfg(timing, []),
                                          maps:is_key(K, track_infer:defaults())]),
    Zones = [{to_bin(maps:get(id, Z)), maps:get(lat, Z), maps:get(lon, Z),
              maps:get(radius_m, Z, 150)}
             || Z <- cfg(zones, []), is_map(Z),
                maps:is_key(lat, Z), maps:is_key(lon, Z)],
    maps:merge(track_infer:defaults(), Overrides#{zones => Zones}).

%% Auto-discovery: which sources may create devices for identifiers nobody
%% configured, and how many at most. On by default for the LAN (ARP gives
%% stable MACs), Erlang messages (a sender clearly meant it) and local
%% Bluetooth scans (track_bt only discovers stable addresses); off for BLE
%% (ESPresense), where phones rotate their addresses every few minutes and
%% every rotation would become a new "device". {discover, false} turns it off entirely.
%% forget_unnamed_after_s is how long an unnamed discovered device may go
%% unseen before track_engine forgets it (stale_unnamed/4); undefined keeps
%% them. Set in days, {forget_unnamed_after_d, 7}, false to keep them.
-spec discovery() -> #{sources := [atom()], max_devices := non_neg_integer(),
                       forget_unnamed_after_s := pos_integer() | undefined}.
discovery() ->
    case cfg(discover, []) of
        false -> #{sources => [], max_devices => 0, forget_unnamed_after_s => undefined};
        Props when is_list(Props) ->
            #{sources => proplists:get_value(sources, Props, [lan, erl, bt]),
              max_devices => proplists:get_value(max_devices, Props, 500),
              forget_unnamed_after_s =>
                  case proplists:get_value(forget_unnamed_after_d, Props, 7) of
                      D when is_number(D), D > 0 -> round(D * 86400);
                      _ -> undefined
                  end}
    end.

%% Relative to the run directory, never priv/ -- same rule as memory_store.
data_dir() ->
    cfg(data_dir, "data").

%%--------------------------------------------------------------------
%% Identifiers and observations
%%--------------------------------------------------------------------

%% Canonical form, so config and sources agree on spelling: binaries
%% throughout, MACs lowercased with colons.
norm_ident({mac, M}) -> {mac, string:lowercase(binary:replace(to_bin(M), <<"-">>, <<":">>, [global]))};
norm_ident({ip, I}) -> {ip, to_bin(I)};
norm_ident({ble, B}) -> {ble, to_bin(B)};
norm_ident({bt, M}) -> {bt, string:lowercase(binary:replace(to_bin(M), <<"-">>, <<":">>, [global]))};
norm_ident({owntracks, U, D}) -> {owntracks, to_bin(U), to_bin(D)};
norm_ident({ha, E}) -> {ha, to_bin(E)};
norm_ident(Other) -> Other.

%% {ok, Normalised} | {error, Reason}. Everything arriving from outside goes
%% through here: a malformed message must be counted, never crash anything.
validate_ident(Ident) ->
    try norm_ident(Ident) of
        {mac, M} = I ->
            check(re:run(M, "^([0-9a-f]{2}:){5}[0-9a-f]{2}$") =/= nomatch, I, bad_mac);
        {ip, Ip} = I ->
            check(element(1, inet:parse_address(binary_to_list(Ip))) =:= ok, I, bad_ip);
        {ble, B} = I -> check(short_bin(B), I, bad_ble);
        {bt, M} = I ->
            check(re:run(M, "^([0-9a-f]{2}:){5}[0-9a-f]{2}$") =/= nomatch, I, bad_bt);
        {owntracks, U, D} = I -> check(short_bin(U) andalso short_bin(D), I, bad_owntracks);
        {ha, E} = I -> check(short_bin(E), I, bad_ha);
        _ -> {error, unknown_ident_type}
    catch
        _:_ -> {error, bad_ident}
    end.

validate_obs({room, R, D}) when is_number(D), D >= 0 ->
    try to_bin(R) of
        B -> check(short_bin(B), {room, B, D}, bad_room)
    catch _:_ -> {error, bad_room}
    end;
validate_obs({gps, Lat, Lon, Acc} = O)
  when is_number(Lat), is_number(Lon), is_number(Acc),
       Lat >= -90, Lat =< 90, Lon >= -180, Lon =< 180, Acc >= 0 ->
    {ok, O};
validate_obs({lan, S} = O) when S =:= up; S =:= down ->
    {ok, O};
validate_obs({bt, S} = O) when S =:= up; S =:= down ->
    {ok, O};
validate_obs({zone, Name, Dir}) when Dir =:= enter; Dir =:= exit ->
    try to_bin(Name) of
        B -> check(short_bin(B), {zone, B, Dir}, bad_zone)
    catch _:_ -> {error, bad_zone}
    end;
validate_obs({ha_state, S}) ->
    try to_bin(S) of
        B -> check(short_bin(B), {ha_state, B}, bad_ha_state)
    catch _:_ -> {error, bad_ha_state}
    end;
validate_obs(_) ->
    {error, unknown_obs_type}.

check(true, Value, _Reason) -> {ok, Value};
check(false, _Value, Reason) -> {error, Reason}.

short_bin(B) -> is_binary(B) andalso byte_size(B) > 0 andalso byte_size(B) =< ?MAX_BIN.

to_bin(B) when is_binary(B) -> B;
to_bin(A) when is_atom(A) -> atom_to_binary(A);
to_bin(L) when is_list(L) -> unicode:characters_to_binary(L).

%% Where a subject is, read off its devices: [{#track_device{}, Presence}]
%% with Presence a #track_presence{} or undefined. Pure.
%%
%% Any device at home puts the subject at home -- `home' if one of them is
%% fresh (high confidence), `probably_home' if all are stale or intermittent
%% tags. Otherwise a zone, then away, then unknown. Returns
%% {Status, DevicesBehindIt, LastSeen}, Status one of home | probably_home |
%% {zone, Name} | away | unknown | unseen.
subject_status(DevPs) ->
    Seen = [{D, P} || {D, #track_presence{} = P} <- DevPs],
    LastSeen = case [T || {_, P} <- Seen, T <- [last_seen(P)], is_integer(T)] of
                   [] -> undefined;
                   Ts -> lists:max(Ts)
               end,
    At = fun(Pred) -> [D || {D, #track_presence{macro = M} = P} <- Seen, Pred(M, P)] end,
    Home = At(fun(M, _) -> M =:= home end),
    Fresh = At(fun(M, #track_presence{confidence = C}) -> M =:= home andalso C =:= high end),
    Zones = At(fun(M, _) -> is_tuple(M) andalso element(1, M) =:= zone end),
    Away = At(fun(M, _) -> M =:= away end),
    if
        Fresh =/= [] -> {home, Home, LastSeen};
        Home =/= [] -> {probably_home, Home, LastSeen};
        Zones =/= [] ->
            [Z | _] = lists:reverse(lists:sort(
                                      [{last_seen(P), M} || {D, #track_presence{macro = M} = P} <- Seen,
                                                            lists:member(D, Zones)])),
            {element(2, Z), Zones, LastSeen};
        Away =/= [] -> {away, Away, LastSeen};
        LastSeen =/= undefined -> {unknown, [], LastSeen};
        true -> {unseen, [], undefined}
    end.

%% A LAN device's address from its settings section: {host, "192.168.1.x"},
%% or {mac, "aa:bb:..."} for the IP the tracker last saw it at (so a new
%% DHCP lease doesn't break it). undefined if neither is set or known.
%%   track:address(bravia), track:address(google_cast)
-spec address(atom()) -> binary() | undefined.
address(Section) ->
    case {setting(Section, host), setting(Section, mac)} of
        {undefined, undefined} -> undefined;
        {undefined, Mac} -> ip_of_mac(string:lowercase(Mac));
        {Host, _} -> Host
    end.

ip_of_mac(Mac) ->
    try track_store:device({mac, Mac}) of
        #track_device{meta = Meta} -> maps:get(ip, Meta, undefined);
        _ -> undefined
    catch _:_ -> undefined
    end.

setting(Section, Key) ->
    case inky_env:get([Section, Key], undefined) of
        V when V =:= undefined; V =:= ""; V =:= <<>> -> undefined;
        V -> unicode:characters_to_binary(V)
    end.

%% Ask every device seen at home right now something, in parallel, within
%% TimeoutMs overall: Probe(Mac, Ip) returns {ok, Found} or anything else.
%% For finding a kind of device to set up (a TV, a Nest Hub). [Found].
-spec probe_online(fun((binary(), binary()) -> {ok, term()} | term()), timeout()) -> [term()].
probe_online(Probe, TimeoutMs) ->
    Online = try [{M, Ip} || #track_device{id = {mac, M}, meta = #{ip := Ip}} = D <- track_store:devices(),
                              case track_store:presence(D#track_device.id) of
                                  #track_presence{macro = home} -> true;
                                  _ -> false
                              end]
             catch _:_ -> []
             end,
    Self = self(),
    Tag = make_ref(),
    Pids = [spawn(fun() -> Self ! {Tag, try Probe(Mac, Ip) catch _:_ -> failed end} end)
            || {Mac, Ip} <- Online],
    Found = collect(Tag, length(Pids), erlang:monotonic_time(millisecond) + TimeoutMs, []),
    [exit(P, kill) || P <- Pids],
    Found.

collect(_Tag, 0, _Deadline, Acc) -> lists:reverse(Acc);
collect(Tag, N, Deadline, Acc) ->
    receive
        {Tag, {ok, Found}} -> collect(Tag, N - 1, Deadline, [Found | Acc]);
        {Tag, _} -> collect(Tag, N - 1, Deadline, Acc)
    after max(0, Deadline - erlang:monotonic_time(millisecond)) ->
        lists:reverse(Acc)
    end.
