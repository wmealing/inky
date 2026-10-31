-module(track_infer).

%% Where is one device? Pure functions only: no processes, no Mnesia, no
%% clock. track_engine gathers the evidence and the previous presence, calls
%% infer/6, and does all the writing; this module only decides. That split is
%% what lets the rules be unit-tested (test/track_infer_tests.erl) and lets
%% the raw log be replayed through them later.
%%
%% Each device is inferred on its own. Nothing here combines devices: "the
%% phone is home" never becomes "Wade is home". That is a later layer.
%%
%% Evidence is a list of {Key, ObservedAt, Observation}, holding the newest
%% observation per key -- one per room for BLE, one each for lan/bt/gps/zone/ha,
%% plus `prior', a placeholder seeded from the persisted presence at boot so a
%% restart doesn't instantly forget everything (see track_engine:init/1).

-include("track.hrl").

-export([infer/6, changed/2, defaults/0, evidence_key/1, classify/2,
         distance_m/4]).

-define(EARTH_RADIUS_M, 6371000).

%% Every tunable, with its default. track:timing/0 overlays sys.config.
defaults() ->
    #{room_ttl_s      => 30,     %% BLE report older than this is not "in the room"
      room_margin_m   => 1.0,    %% a new room must be this much closer...
      room_confirm    => 2,      %% ...for this many reports in a row
      away_grace_s    => 600,    %% no local evidence this long before away is possible
      unknown_after_s => 3600,   %% nothing at all this long -> unknown
      sighting_ttl_s  => 900,    %% sighting device seen within this -> confidently home
      gps_max_acc_m   => 250,    %% coarser GPS fixes are ignored
      zones           => []}.    %% [{NameBin, Lat, Lon, RadiusM}], "home" first by convention

%% Which evidence slot an observation overwrites.
evidence_key({room, Room, _Dist}) -> {room, Room};
evidence_key({gps, _, _, _})     -> gps;
evidence_key({lan, _})           -> lan;
evidence_key({bt, _})            -> bt;
evidence_key({zone, _, _})       -> zone;
evidence_key({ha_state, _})      -> ha;
evidence_key({prior, _})         -> prior.

%% Whether a presence change is a *transition* (closes a stay, emits an
%% event). Confidence, last_seen and hysteresis bookkeeping are not.
changed(undefined, _New) -> true;
changed(#track_presence{macro = M, room = R}, #track_presence{macro = M, room = R}) -> false;
changed(_, _) -> true.

-spec infer(#track_device{}, [{term(), integer(), tuple()}],
            #track_presence{} | undefined, {obs, tuple()} | tick,
            integer(), map()) -> #track_presence{}.
infer(#track_device{id = Id, presence = Kind}, Evidence, Prev0, Event, Now, Cfg0) ->
    Cfg = maps:merge(defaults(), Cfg0),
    Prev = case Prev0 of
               undefined -> #track_presence{device = Id};
               _ -> Prev0
           end,
    Classified = [{Ts, classify(Obs, Cfg)} || {_Key, Ts, Obs} <- Evidence],
    HomeEv = [{Ts, Src} || {Ts, {home, Src}} <- Classified],
    AwayEv = [{Ts, Macro, Src} || {Ts, {away, Macro, Src}} <- Classified],
    LastHome = newest([Ts || {Ts, _} <- HomeEv]),
    LastAny = newest([Ts || {_K, Ts, Obs} <- Evidence, says_where(Obs, Cfg)]),
    {Macro, Confidence, Why} =
        case Kind of
            sighting -> macro_sighting(HomeEv, LastHome, Prev, Now, Cfg);
            _ -> macro_beacon(HomeEv, AwayEv, LastHome, LastAny, Prev, Now, Cfg)
        end,
    {Room, Pending} =
        case Macro of
            home -> room(Kind, Evidence, Prev, Event, Now, Cfg);
            _ -> {undefined, undefined}
        end,
    Prev#track_presence{
        macro = Macro,
        room = Room,
        confidence = Confidence,
        evidence = Why,
        pending = Pending,
        since = since(Prev#track_presence.macro, Macro, Prev#track_presence.since, Now),
        room_since = since(Prev#track_presence.room, Room, Prev#track_presence.room_since, Now),
        last_seen = case LastAny of
                        undefined -> Prev#track_presence.last_seen;
                        _ -> LastAny
                    end}.

%%--------------------------------------------------------------------
%% Macro: home / away / zone / unknown
%%--------------------------------------------------------------------

%% A beacon (phone, car) advertises continuously, so its silence means
%% something -- but only after away_grace_s, because Android drops Wi-Fi in
%% doze and BLE scans miss. Even then silence alone never produces `away':
%% that needs positive away evidence newer than the last home evidence.
macro_beacon(HomeEv, AwayEv, LastHome, LastAny, Prev, Now, Cfg) ->
    Grace = maps:get(away_grace_s, Cfg),
    Unknown = maps:get(unknown_after_s, Cfg),
    case LastHome =/= undefined andalso Now - LastHome =< Grace of
        true ->
            {home, high, sources([S || {Ts, S} <- HomeEv, Now - Ts =< Grace])};
        false ->
            case newest_away(AwayEv, LastHome, Now, Unknown) of
                {_Ts, Macro, Src} ->
                    {Macro, high, [Src]};
                none ->
                    hold(LastAny, Prev, Now, Unknown)
            end
    end.

%% A sighting device (Tile) advertises intermittently, so not seeing it
%% proves nothing. It can be confidently home, or "last seen home", and never
%% away or unknown through silence.
macro_sighting(HomeEv, LastHome, Prev, Now, Cfg) ->
    Ttl = maps:get(sighting_ttl_s, Cfg),
    case LastHome of
        undefined ->
            case Prev#track_presence.macro of
                unknown -> {unknown, none, []};
                M -> {M, low, Prev#track_presence.evidence}
            end;
        T when Now - T =< Ttl ->
            {home, high, sources([S || {Ts, S} <- HomeEv, Now - Ts =< Ttl])};
        T ->
            {home, low, sources([S || {Ts, S} <- HomeEv, Ts =:= T])}
    end.

%% Nothing fresh either way: keep the last answer at low confidence until the
%% evidence is old enough that "unknown" is the honest answer.
hold(undefined, _Prev, _Now, _Unknown) ->
    {unknown, none, []};
hold(LastAny, _Prev, Now, Unknown) when Now - LastAny > Unknown ->
    {unknown, none, []};
hold(_LastAny, #track_presence{macro = unknown}, _Now, _Unknown) ->
    {unknown, none, []};
hold(_LastAny, #track_presence{macro = M, evidence = Why}, _Now, _Unknown) ->
    {M, low, Why}.

newest_away(AwayEv, LastHome, Now, Unknown) ->
    Eligible = [A || {Ts, _, _} = A <- AwayEv,
                     Now - Ts =< Unknown,
                     LastHome =:= undefined orelse Ts > LastHome],
    case lists:reverse(lists:keysort(1, Eligible)) of
        [Newest | _] -> Newest;
        [] -> none
    end.

%%--------------------------------------------------------------------
%% Room
%%--------------------------------------------------------------------

%% Sighting devices: wherever it was last seen, however long ago. The age is
%% reported alongside (room_since / last_seen), so this is not a claim that
%% it's there now. With no room evidence held (after a restart, only `prior'
%% is), the last known room carries over rather than being forgotten.
room(sighting, Evidence, Prev, _Event, _Now, _Cfg) ->
    case lists:reverse(lists:keysort(2, [E || {{room, _}, _, _} = E <- Evidence])) of
        [{{room, R}, _, _} | _] -> {R, undefined};
        [] -> {Prev#track_presence.room, undefined}
    end;

%% Beacons: nearest fresh node, with hysteresis so two adjacent nodes don't
%% flip-flop. The current room is kept unless a rival is closer by
%% room_margin_m for room_confirm consecutive BLE reports, or the current room
%% has gone stale.
room(_Beacon, Evidence, Prev, Event, Now, Cfg) ->
    Ttl = maps:get(room_ttl_s, Cfg),
    Fresh = [{R, D} || {{room, R}, Ts, {room, _, D}} <- Evidence, Now - Ts < Ttl],
    case Fresh of
        [] ->
            {undefined, undefined};
        _ ->
            [{Best, BestD} | _] = lists:keysort(2, Fresh),
            Cur = Prev#track_presence.room,
            case lists:keyfind(Cur, 1, Fresh) of
                false ->
                    {Best, undefined};
                {Cur, _} when Best =:= Cur ->
                    {Cur, undefined};
                {Cur, CurD} when CurD - BestD >= map_get(room_margin_m, Cfg) ->
                    Count = confirm_count(Prev#track_presence.pending, Best, Event),
                    case Count >= maps:get(room_confirm, Cfg) of
                        true -> {Best, undefined};
                        false when Count =:= 0 -> {Cur, undefined};
                        false -> {Cur, {Best, Count}}
                    end;
                {Cur, _} ->
                    {Cur, undefined}
            end
    end.

%% Only a BLE report advances the count; a LAN poll or a timer tick re-running
%% inference mustn't confirm a room switch on its own.
confirm_count({Best, N}, Best, {obs, {room, _, _}}) -> N + 1;
confirm_count({Best, N}, Best, _Other)              -> N;
confirm_count(_, _Best, {obs, {room, _, _}})        -> 1;
confirm_count(_, _Best, _Other)                     -> 0.

%%--------------------------------------------------------------------
%% Classifying observations
%%--------------------------------------------------------------------

%% {home, Source} | {away, Macro, Source} | none
classify({room, _, _}, _Cfg) -> {home, ble};
classify({lan, up}, _Cfg) -> {home, lan};
classify({lan, down}, _Cfg) -> none;
classify({bt, up}, _Cfg) -> {home, bt};
classify({bt, down}, _Cfg) -> none;
classify({zone, Name, enter}, Cfg) ->
    case is_home(Name, Cfg) of
        true -> {home, zone};
        false -> {away, {zone, Name}, zone}
    end;
classify({zone, Name, exit}, Cfg) ->
    %% Leaving home says "away"; leaving anywhere else says nothing useful.
    case is_home(Name, Cfg) of
        true -> {away, away, zone};
        false -> none
    end;
classify({gps, Lat, Lon, Acc}, Cfg) ->
    Zones = maps:get(zones, Cfg),
    case Acc =< maps:get(gps_max_acc_m, Cfg) andalso Zones =/= [] of
        false ->
            none;
        true ->
            case [N || {N, ZLat, ZLon, R} <- Zones,
                       distance_m(Lat, Lon, ZLat, ZLon) =< R] of
                [] -> {away, away, gps};
                [N | _] ->
                    case is_home(N, Cfg) of
                        true -> {home, gps};
                        false -> {away, {zone, N}, gps}
                    end
            end
    end;
classify({ha_state, <<"home">>}, _Cfg) -> {home, ha};
classify({ha_state, <<"not_home">>}, _Cfg) -> {away, away, ha};
classify({ha_state, <<"unknown">>}, _Cfg) -> none;
classify({ha_state, <<"unavailable">>}, _Cfg) -> none;
classify({ha_state, Zone}, _Cfg) when is_binary(Zone) -> {away, {zone, Zone}, ha};
classify(_Other, _Cfg) -> none.

%% Does this observation say anything about where the device is? `lan down'
%% does not (a sleeping phone), nor does garbage; `prior' does, in that the
%% device was somewhere known at that time.
says_where({prior, _}, _Cfg) -> true;
says_where(Obs, Cfg) -> classify(Obs, Cfg) =/= none.

is_home(Name, _Cfg) ->
    string:lowercase(to_bin(Name)) =:= <<"home">>.

%% Haversine. Accurate to well under a metre at geofence scale.
distance_m(Lat1, Lon1, Lat2, Lon2) ->
    Rad = math:pi() / 180,
    DLat = (Lat2 - Lat1) * Rad,
    DLon = (Lon2 - Lon1) * Rad,
    A = math:pow(math:sin(DLat / 2), 2)
        + math:cos(Lat1 * Rad) * math:cos(Lat2 * Rad) * math:pow(math:sin(DLon / 2), 2),
    2 * ?EARTH_RADIUS_M * math:atan2(math:sqrt(A), math:sqrt(1 - A)).

%%--------------------------------------------------------------------
%% Helpers
%%--------------------------------------------------------------------

newest([]) -> undefined;
newest(L) -> lists:max(L).

sources(L) -> lists:usort(L).

since(Same, Same, Since, Now) when Since =:= undefined -> Now;
since(Same, Same, Since, _Now) -> Since;
since(_Old, _New, _Since, Now) -> Now.

to_bin(B) when is_binary(B) -> B;
to_bin(A) when is_atom(A) -> atom_to_binary(A);
to_bin(L) when is_list(L) -> unicode:characters_to_binary(L).
