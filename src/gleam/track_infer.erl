-module(track_infer).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_config/0, defaults/0, distance_m/4, classify/2, presence/6, infer/6, transition/2, changed/2, slot/1, evidence_key/1]).
-export_type([place/0, confidence/0, source/0, kind/0, link/0, crossing/0, observation/0, evidence/0, event/0, slot/0, zone/0, config/0, presence/0, classified/0]).
-moduledoc(~" Where is one device? Pure functions only: no processes, no Mnesia, no
 clock. track_engine gathers the evidence and the previous presence, calls
 infer/6, and does all the writing; this module only decides. That split is
 what lets the rules be unit-tested (test/track_infer_tests.erl) and lets
 the raw log be replayed through them later.

 Each device is inferred on its own. Nothing here combines devices: \"the
 phone is home\" never becomes \"Wade is home\". That is a later layer.

 Evidence is a list of {Key, ObservedAt, Observation}, holding the newest
 observation per key -- one per room for BLE, one each for lan/bt/gps/zone/ha,
 plus `prior', a placeholder seeded from the persisted presence at boot so a
 restart doesn't instantly forget everything (see track_engine:init/1).

 Erlang calls infer/6, changed/2, evidence_key/1 and defaults/0 with the
 terms it always has (track.hrl records, observation tuples, the
 track:timing/0 map); track_infer_ffi turns them into the types below and
 back. The rules themselves are presence/6 and what it calls.").

-type place() :: home | away | {at_zone, binary()} | unknown.

-type confidence() :: high | low | no_confidence.

-type source() :: ble | bt | gps | ha | lan | geofence.

-type kind() :: beacon | sighting.

-type link() :: up | down.

-type crossing() :: enter | exit.

-type observation() :: {in_room, binary(), float()} | {gps_fix, float(), float(), float()} | {lan_link, link()} | {bt_link, link()} | {zone_crossing, binary(), crossing()} | {ha_state, binary()} | prior | unrecognised.

-type evidence() :: {evidence, integer(), observation()}.

-type event() :: {observed, observation()} | tick.

-type slot() :: {room_slot, binary()} | gps_slot | lan_slot | bt_slot | zone_slot | ha_slot | prior_slot.

-type zone() :: {zone, binary(), float(), float(), float()}.

-type config() :: {config, integer(), float(), integer(), integer(), integer(), integer(), float(), list(zone())}.

-type presence() :: {presence, place(), gleam@option:option(binary()), confidence(), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option(integer()), gleam@option:option({binary(), integer()}), list(source())}.

-type classified() :: {says_home, source()} | {says_away, place(), source()} | says_nothing.

-spec default_config() -> config().
-doc(~" Every tunable, with its default. track:timing/0 overlays sys.config.").
default_config() ->
    {config, 30, 1.0, 2, 600, 3600, 900, 250.0, []}.

-spec defaults() -> gleam@dynamic:dynamic_().
-doc(~" default_config/0 as the map track:timing/0 overlays.").
defaults() ->
    track_infer_ffi:config_term(default_config()).

-spec since(FEZ, FEZ, gleam@option:option(integer()), integer()) -> gleam@option:option(integer()).
since(Old, New, Since, Now) ->
    case {Old =:= New, Since} of
        {true, none} ->
            {some, Now};

        {true, _} ->
            Since;

        {false, _} ->
            {some, Now}
    end.

-spec confirm_count(gleam@option:option({binary(), integer()}), binary(), event()) -> integer().
-doc(~" Only a BLE report advances the count; a LAN poll or a timer tick re-running
 inference mustn't confirm a room switch on its own.").
confirm_count(Pending, Best, Event) ->
    Ble = case Event of
        {observed, {in_room, _, _}} ->
            true;

        _ ->
            false
    end,
    case {Pending, Ble} of
        {{some, {Room, N}}, true} when Room =:= Best ->
            N + 1;

        {{some, {Room@1, N@1}}, false} when Room@1 =:= Best ->
            N@1;

        {_, true} ->
            1;

        {_, false} ->
            0
    end.

-spec float_compare(float(), float()) -> gleam@order:order().
float_compare(A, B) ->
    case {A < B, A > B} of
        {true, _} ->
            lt;

        {_, true} ->
            gt;

        {_, _} ->
            eq
    end.

-spec room_beacon(list(evidence()), presence(), event(), integer(), config()) -> {gleam@option:option(binary()), gleam@option:option({binary(), integer()})}.
-doc(~" Beacons: nearest fresh node, with hysteresis so two adjacent nodes don't
 flip-flop. The current room is kept unless a rival is closer by
 room_margin_m for room_confirm consecutive BLE reports, or the current room
 has gone stale.").
room_beacon(Evidence, Prev, Event, Now, Cfg) ->
    Fresh = gleam@list:filter_map(Evidence, fun(E) ->
        case erlang:element(3, E) of
            {in_room, Room, Distance} when (Now - erlang:element(2, E)) < erlang:element(2, Cfg) ->
                {ok, {Room, Distance}};

            _ ->
                {error, nil}
        end
    end),
    case gleam@list:sort(Fresh, fun(A, B) ->
        float_compare(erlang:element(2, A), erlang:element(2, B))
    end) of
        [] ->
            {none, none};

        [{Best, Best_d} | _] ->
            Current = gleam@list:find(Fresh, fun(F) ->
                {some, erlang:element(1, F)} =:= erlang:element(3, Prev)
            end),
            case Current of
                {error, nil} ->
                    {{some, Best}, none};

                {ok, {Cur, _}} when Cur =:= Best ->
                    {{some, Cur}, none};

                {ok, {Cur@1, Cur_d}} when (Cur_d - Best_d) >= erlang:element(3, Cfg) ->
                    Count = confirm_count(erlang:element(8, Prev), Best, Event),
                    case {Count >= erlang:element(4, Cfg), Count} of
                        {true, _} ->
                            {{some, Best}, none};

                        {false, 0} ->
                            {{some, Cur@1}, none};

                        {false, _} ->
                            {{some, Cur@1}, {some, {Best, Count}}}
                    end;

                {ok, {Cur@2, _}} ->
                    {{some, Cur@2}, none}
            end
    end.

-spec newest_first(list(FES), fun((FES) -> integer())) -> list(FES).
-doc(~" Newest first by At; among equals, the later in the list first.").
newest_first(Items, At) ->
    _pipe = Items,
    _pipe@1 = gleam@list:sort(_pipe, fun(A, B) ->
        gleam@int:compare(At(A), At(B))
    end),
    lists:reverse(_pipe@1).

-spec room_sighting(list(evidence()), presence()) -> {gleam@option:option(binary()), gleam@option:option({binary(), integer()})}.
-doc(~" Sighting devices: wherever it was last seen, however long ago. The age is
 reported alongside (room_since / last_seen), so this is not a claim that
 it's there now. With no room evidence held (after a restart, only `prior'
 is), the last known room carries over rather than being forgotten.").
room_sighting(Evidence, Prev) ->
    Rooms = gleam@list:filter_map(Evidence, fun(E) ->
        case erlang:element(3, E) of
            {in_room, Room, _} ->
                {ok, {erlang:element(2, E), Room}};

            _ ->
                {error, nil}
        end
    end),
    case newest_first(Rooms, fun gleam@pair:first/1) of
        [{_, Room} | _] ->
            {{some, Room}, none};

        [] ->
            {erlang:element(3, Prev), none}
    end.

-spec room(kind(), list(evidence()), presence(), event(), integer(), config()) -> {gleam@option:option(binary()), gleam@option:option({binary(), integer()})}.
room(Kind, Evidence, Prev, Event, Now, Cfg) ->
    case Kind of
        sighting ->
            room_sighting(Evidence, Prev);

        beacon ->
            room_beacon(Evidence, Prev, Event, Now, Cfg)
    end.

-spec hold(gleam@option:option(integer()), presence(), integer(), integer()) -> {place(), confidence(), list(source())}.
-doc(~" Nothing fresh either way: keep the last answer at low confidence until the
 evidence is old enough that \"unknown\" is the honest answer.").
hold(Last_any, Prev, Now, Unknown_after) ->
    case {Last_any, erlang:element(2, Prev)} of
        {none, _} ->
            {unknown, no_confidence, []};

        {{some, T}, _} when (Now - T) > Unknown_after ->
            {unknown, no_confidence, []};

        {_, unknown} ->
            {unknown, no_confidence, []};

        {_, Place} ->
            {Place, low, erlang:element(9, Prev)}
    end.

-spec newest_away(list({integer(), place(), source()}), gleam@option:option(integer()), integer(), integer()) -> gleam@option:option({integer(), place(), source()}).
newest_away(Away_ev, Last_home, Now, Unknown_after) ->
    _pipe = Away_ev,
    _pipe@1 = gleam@list:filter(_pipe, fun(A) ->
        ((Now - erlang:element(1, A)) =< Unknown_after) andalso case Last_home of
            none ->
                true;

            {some, Home} ->
                erlang:element(1, A) > Home
        end
    end),
    _pipe@2 = newest_first(_pipe@1, fun(A) ->
        erlang:element(1, A)
    end),
    _pipe@3 = gleam@list:first(_pipe@2),
    gleam@option:from_result(_pipe@3).

-spec source_rank(source()) -> integer().
source_rank(Source) ->
    case Source of
        ble ->
            0;

        bt ->
            1;

        gps ->
            2;

        ha ->
            3;

        lan ->
            4;

        geofence ->
            5
    end.

-spec sources(list(source())) -> list(source()).
-doc(~" Distinct, in the order of their Erlang names (ble, bt, gps, ha, lan,
 zone), as the evidence lists have always been.").
sources(Sources) ->
    _pipe = Sources,
    _pipe@1 = gleam@list:unique(_pipe),
    gleam@list:sort(_pipe@1, fun(A, B) ->
        gleam@int:compare(source_rank(A), source_rank(B))
    end).

-spec fresh_sources(list({integer(), source()}), integer(), integer()) -> list(source()).
fresh_sources(Home_ev, Now, Ttl) ->
    _pipe = Home_ev,
    _pipe@1 = gleam@list:filter(_pipe, fun(E) ->
        (Now - erlang:element(1, E)) =< Ttl
    end),
    _pipe@2 = gleam@list:map(_pipe@1, fun gleam@pair:second/1),
    sources(_pipe@2).

-spec place_beacon(list({integer(), source()}), list({integer(), place(), source()}), gleam@option:option(integer()), gleam@option:option(integer()), presence(), integer(), config()) -> {place(), confidence(), list(source())}.
-doc(~" A beacon (phone, car) advertises continuously, so its silence means
 something -- but only after away_grace_s, because Android drops Wi-Fi in
 doze and BLE scans miss. Even then silence alone never produces `away':
 that needs positive away evidence newer than the last home evidence.").
place_beacon(Home_ev, Away_ev, Last_home, Last_any, Prev, Now, Cfg) ->
    case Last_home of
        {some, T} when (Now - T) =< erlang:element(5, Cfg) ->
            {home, high, fresh_sources(Home_ev, Now, erlang:element(5, Cfg))};

        _ ->
            case newest_away(Away_ev, Last_home, Now, erlang:element(6, Cfg)) of
                {some, {_, Place, Src}} ->
                    {Place, high, [Src]};

                none ->
                    hold(Last_any, Prev, Now, erlang:element(6, Cfg))
            end
    end.

-spec place_sighting(list({integer(), source()}), gleam@option:option(integer()), presence(), integer(), config()) -> {place(), confidence(), list(source())}.
-doc(~" A sighting device (Tile) advertises intermittently, so not seeing it
 proves nothing. It can be confidently home, or \"last seen home\", and never
 away or unknown through silence.").
place_sighting(Home_ev, Last_home, Prev, Now, Cfg) ->
    case Last_home of
        none ->
            case erlang:element(2, Prev) of
                unknown ->
                    {unknown, no_confidence, []};

                Place ->
                    {Place, low, erlang:element(9, Prev)}
            end;

        {some, T} when (Now - T) =< erlang:element(7, Cfg) ->
            {home, high, fresh_sources(Home_ev, Now, erlang:element(7, Cfg))};

        {some, T@1} ->
            {home, low, begin
                _pipe = Home_ev,
                _pipe@1 = gleam@list:filter(_pipe, fun(E) ->
                    erlang:element(1, E) =:= T@1
                end),
                _pipe@2 = gleam@list:map(_pipe@1, fun gleam@pair:second/1),
                sources(_pipe@2)
            end}
    end.

-spec newest(list(integer())) -> gleam@option:option(integer()).
newest(Times) ->
    _pipe = gleam@list:max(Times, fun gleam@int:compare/2),
    gleam@option:from_result(_pipe).

-spec is_home(binary()) -> boolean().
is_home(Name) ->
    string:lowercase(Name) =:= ~"home".

-spec square(float()) -> float().
square(X) ->
    X * X.

-spec distance_m(float(), float(), float(), float()) -> float().
-doc(~" Haversine. Accurate to well under a metre at geofence scale.").
distance_m(Lat1, Lon1, Lat2, Lon2) ->
    Rad = math:pi() / 180.0,
    Dlat = (Lat2 - Lat1) * Rad,
    Dlon = (Lon2 - Lon1) * Rad,
    A = square(math:sin(Dlat / 2.0)) + ((math:cos(Lat1 * Rad) * math:cos(Lat2 * Rad)) * square(math:sin(Dlon / 2.0))),
    (2.0 * 6371000.0) * math:atan2(math:sqrt(A), math:sqrt(1.0 - A)).

-spec classify(observation(), config()) -> classified().
classify(Obs, Cfg) ->
    case Obs of
        {in_room, _, _} ->
            {says_home, ble};

        {lan_link, up} ->
            {says_home, lan};

        {lan_link, down} ->
            says_nothing;

        {bt_link, up} ->
            {says_home, bt};

        {bt_link, down} ->
            says_nothing;

        {zone_crossing, Name, enter} ->
            case is_home(Name) of
                true ->
                    {says_home, geofence};

                false ->
                    {says_away, {at_zone, Name}, geofence}
            end;

        {zone_crossing, Name@1, exit} ->
            case is_home(Name@1) of
                true ->
                    {says_away, away, geofence};

                false ->
                    says_nothing
            end;

        {gps_fix, Lat, Lon, Accuracy} ->
            case (Accuracy =< erlang:element(8, Cfg)) andalso (erlang:element(9, Cfg) /= []) of
                false ->
                    says_nothing;

                true ->
                    case gleam@list:find(erlang:element(9, Cfg), fun(Z) ->
                        distance_m(Lat, Lon, erlang:element(3, Z), erlang:element(4, Z)) =< erlang:element(5, Z)
                    end) of
                        {error, nil} ->
                            {says_away, away, gps};

                        {ok, Zone} ->
                            case is_home(erlang:element(2, Zone)) of
                                true ->
                                    {says_home, gps};

                                false ->
                                    {says_away, {at_zone, erlang:element(2, Zone)}, gps}
                            end
                    end
            end;

        {ha_state, ~"home"} ->
            {says_home, ha};

        {ha_state, ~"not_home"} ->
            {says_away, away, ha};

        {ha_state, ~"unknown"} ->
            says_nothing;

        {ha_state, ~"unavailable"} ->
            says_nothing;

        {ha_state, Zone@1} ->
            {says_away, {at_zone, Zone@1}, ha};

        prior ->
            says_nothing;

        unrecognised ->
            says_nothing
    end.

-spec says_where(observation(), config()) -> boolean().
-doc(~" Does this observation say anything about where the device is? `lan down'
 does not (a sleeping phone), nor does garbage; `prior' does, in that the
 device was somewhere known at that time.").
says_where(Obs, Cfg) ->
    case Obs of
        prior ->
            true;

        _ ->
            classify(Obs, Cfg) /= says_nothing
    end.

-spec presence(kind(), list(evidence()), presence(), event(), integer(), config()) -> presence().
presence(Kind, Evidence, Prev, Event, Now, Cfg) ->
    Classified = gleam@list:map(Evidence, fun(E) ->
        {erlang:element(2, E), classify(erlang:element(3, E), Cfg)}
    end),
    Home_ev = gleam@list:filter_map(Classified, fun(C) ->
        case erlang:element(2, C) of
            {says_home, Src} ->
                {ok, {erlang:element(1, C), Src}};

            _ ->
                {error, nil}
        end
    end),
    Away_ev = gleam@list:filter_map(Classified, fun(C) ->
        case erlang:element(2, C) of
            {says_away, Place, Src} ->
                {ok, {erlang:element(1, C), Place, Src}};

            _ ->
                {error, nil}
        end
    end),
    Last_home = newest(gleam@list:map(Home_ev, fun gleam@pair:first/1)),
    Last_any = begin
        _pipe = Evidence,
        _pipe@1 = gleam@list:filter(_pipe, fun(E) ->
            says_where(erlang:element(3, E), Cfg)
        end),
        _pipe@2 = gleam@list:map(_pipe@1, fun(E) ->
            erlang:element(2, E)
        end),
        newest(_pipe@2)
    end,
    {Place, Confidence, Why} = case Kind of
        sighting ->
            place_sighting(Home_ev, Last_home, Prev, Now, Cfg);

        beacon ->
            place_beacon(Home_ev, Away_ev, Last_home, Last_any, Prev, Now, Cfg)
    end,
    {Room, Pending} = case Place of
        home ->
            room(Kind, Evidence, Prev, Event, Now, Cfg);

        _ ->
            {none, none}
    end,
    {presence, Place, Room, Confidence, since(erlang:element(2, Prev), Place, erlang:element(5, Prev), Now), since(erlang:element(3, Prev), Room, erlang:element(6, Prev), Now), gleam@option:'or'(Last_any, erlang:element(7, Prev)), Pending, Why}.

-spec infer(gleam@dynamic:dynamic_(), list(gleam@dynamic:dynamic_()), gleam@dynamic:dynamic_(), gleam@dynamic:dynamic_(), integer(), gleam@dynamic:dynamic_()) -> gleam@dynamic:dynamic_().
-doc(~" infer(#track_device{}, Evidence, #track_presence{} | undefined,
 {obs, Obs} | tick, Now, TimingMap) -> #track_presence{}.").
infer(Device, Evidence, Prev, Event, Now, Cfg) ->
    Record = track_infer_ffi:prev_record(Device, Prev),
    _pipe = presence(track_infer_ffi:device_kind(Device), gleam@list:map(Evidence, fun track_infer_ffi:evidence/1), track_infer_ffi:presence(Record), track_infer_ffi:event(Event), Now, track_infer_ffi:config(Cfg)),
    fun(_capture) ->
        track_infer_ffi:update(Record, _capture)
    end(_pipe).

-spec transition(gleam@option:option(presence()), presence()) -> boolean().
transition(Old, New) ->
    case Old of
        none ->
            true;

        {some, P} ->
            (erlang:element(2, P) /= erlang:element(2, New)) orelse (erlang:element(3, P) /= erlang:element(3, New))
    end.

-spec changed(gleam@dynamic:dynamic_(), gleam@dynamic:dynamic_()) -> boolean().
-doc(~" Whether a presence change is a *transition* (closes a stay, emits an
 event). Confidence, last_seen and hysteresis bookkeeping are not.").
changed(Prev, New) ->
    transition(track_infer_ffi:maybe_presence(Prev), track_infer_ffi:presence(New)).

-spec slot(observation()) -> slot().
slot(Obs) ->
    case Obs of
        {in_room, Room, _} ->
            {room_slot, Room};

        {gps_fix, _, _, _} ->
            gps_slot;

        {lan_link, _} ->
            lan_slot;

        {bt_link, _} ->
            bt_slot;

        {zone_crossing, _, _} ->
            zone_slot;

        {ha_state, _} ->
            ha_slot;

        prior ->
            prior_slot;

        unrecognised ->
            erlang:error(#{
                gleam_error => panic,
                message => ~"no evidence slot for an unrecognised observation",
                file => ~"src/track_infer.gleam",
                module => ~"track_infer",
                function => ~"slot",
                line => 221
            })
    end.

-spec evidence_key(gleam@dynamic:dynamic_()) -> gleam@dynamic:dynamic_().
-doc(~" Which evidence slot an observation overwrites, as track_engine's ETS key.").
evidence_key(Obs) ->
    track_infer_ffi:slot_term(slot(track_infer_ffi:observation(Obs))).

