-module(track_infer_tests).

-include_lib("eunit/include/eunit.hrl").
-include("../include/track.hrl").

-define(NOW, 1_000_000).
-define(HOME, {<<"home">>, -27.47, 153.02, 150}).
-define(WORK, {<<"work">>, -27.40, 153.10, 200}).
-define(CFG, #{zones => [?HOME, ?WORK]}).

phone() -> #track_device{id = phone, subject = wade, kind = phone, presence = beacon}.
tile()  -> #track_device{id = tile, subject = dog, kind = tile, presence = sighting}.

ago(S) -> ?NOW - S.

ev(Obs, Age) -> {track_infer:evidence_key(Obs), ago(Age), Obs}.

infer(Dev, Evidence) -> infer(Dev, Evidence, undefined).
infer(Dev, Evidence, Prev) -> infer(Dev, Evidence, Prev, tick).
infer(Dev, Evidence, Prev, Event) ->
    track_infer:infer(Dev, Evidence, Prev, Event, ?NOW, ?CFG).

prev(Macro) -> prev(Macro, undefined).
prev(Macro, Room) ->
    #track_presence{device = phone, macro = Macro, room = Room, confidence = high,
                    since = ago(5000), room_since = ago(5000), evidence = [lan]}.

%% Away from home: 5km north-west of the home zone.
gps_out() -> {gps, -27.43, 152.98, 20}.
gps_home() -> {gps, -27.4701, 153.0201, 20}.

%%--------------------------------------------------------------------
%% Macro, beacon devices
%%--------------------------------------------------------------------

no_evidence_is_unknown_test() ->
    P = infer(phone(), []),
    ?assertEqual(unknown, P#track_presence.macro),
    ?assertEqual(none, P#track_presence.confidence).

fresh_lan_is_home_test() ->
    P = infer(phone(), [ev({lan, up}, 30)]),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(high, P#track_presence.confidence),
    ?assertEqual([lan], P#track_presence.evidence),
    ?assertEqual(ago(30), P#track_presence.last_seen).

two_identifiers_fold_into_one_device_test() ->
    %% LAN (via MAC) and BLE are both just evidence for the same device.
    P = infer(phone(), [ev({lan, up}, 30), ev({room, <<"lounge">>, 1.5}, 5)]),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual([ble, lan], P#track_presence.evidence),
    ?assertEqual(<<"lounge">>, P#track_presence.room).

lan_down_says_nothing_test() ->
    P = infer(phone(), [ev({lan, down}, 10)]),
    ?assertEqual(unknown, P#track_presence.macro).

silence_alone_never_makes_away_test() ->
    %% LAN last seen 20 min ago (past the 10 min grace), no away evidence:
    %% hold the previous answer at low confidence.
    P = infer(phone(), [ev({lan, up}, 1200)], prev(home)),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(low, P#track_presence.confidence).

gps_outside_after_grace_is_away_test() ->
    P = infer(phone(), [ev({lan, up}, 1200), ev(gps_out(), 300)], prev(home)),
    ?assertEqual(away, P#track_presence.macro),
    ?assertEqual(high, P#track_presence.confidence),
    ?assertEqual([gps], P#track_presence.evidence).

local_evidence_beats_gps_test() ->
    %% GPS says outside, but the LAN saw it 2 minutes ago: still home.
    P = infer(phone(), [ev({lan, up}, 120), ev(gps_out(), 30)], prev(home)),
    ?assertEqual(home, P#track_presence.macro).

away_evidence_older_than_home_evidence_ignored_test() ->
    %% Left for work in the morning, came back (LAN), then went quiet. The old
    %% GPS fix from before it came home must not make it "away".
    P = infer(phone(), [ev(gps_out(), 3000), ev({lan, up}, 1200)], prev(home)),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(low, P#track_presence.confidence).

inaccurate_gps_ignored_test() ->
    P = infer(phone(), [ev({lan, up}, 1200), ev({gps, -27.43, 152.98, 5000}, 60)], prev(home)),
    ?assertEqual(home, P#track_presence.macro).

gps_inside_home_counts_as_home_test() ->
    P = infer(phone(), [ev(gps_home(), 60)]),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual([gps], P#track_presence.evidence).

gps_in_named_zone_test() ->
    P = infer(phone(), [ev({gps, -27.4001, 153.1001, 20}, 60)], prev(away)),
    ?assertEqual({zone, <<"work">>}, P#track_presence.macro).

zone_transitions_test() ->
    Enter = infer(phone(), [ev({zone, <<"work">>, enter}, 60)], prev(away)),
    ?assertEqual({zone, <<"work">>}, Enter#track_presence.macro),
    Leave = infer(phone(), [ev({lan, up}, 1200), ev({zone, <<"home">>, exit}, 900)], prev(home)),
    ?assertEqual(away, Leave#track_presence.macro),
    Home = infer(phone(), [ev({zone, <<"Home">>, enter}, 60)], prev(away)),
    ?assertEqual(home, Home#track_presence.macro).

ha_states_test() ->
    ?assertEqual(home, (infer(phone(), [ev({ha_state, <<"home">>}, 60)]))#track_presence.macro),
    ?assertEqual(away, (infer(phone(), [ev({ha_state, <<"not_home">>}, 60)]))#track_presence.macro),
    ?assertEqual(unknown, (infer(phone(), [ev({ha_state, <<"unavailable">>}, 60)]))#track_presence.macro).

everything_stale_is_unknown_test() ->
    P = infer(phone(), [ev({lan, up}, 7200)], prev(home)),
    ?assertEqual(unknown, P#track_presence.macro).

prior_holds_macro_after_restart_test() ->
    %% After a restart only the seeded `prior' exists.
    Fresh = infer(phone(), [ev({prior, home}, 300)], prev(home)),
    ?assertEqual(home, Fresh#track_presence.macro),
    ?assertEqual(low, Fresh#track_presence.confidence),
    Old = infer(phone(), [ev({prior, home}, 7200)], prev(home)),
    ?assertEqual(unknown, Old#track_presence.macro).

since_tracks_macro_changes_test() ->
    Same = infer(phone(), [ev({lan, up}, 30)], prev(home)),
    ?assertEqual(ago(5000), Same#track_presence.since),
    Changed = infer(phone(), [ev({lan, up}, 30)], prev(away)),
    ?assertEqual(?NOW, Changed#track_presence.since).

%%--------------------------------------------------------------------
%% Room, beacon devices
%%--------------------------------------------------------------------

nearest_fresh_room_test() ->
    P = infer(phone(), [ev({room, <<"lounge">>, 3.0}, 5), ev({room, <<"kitchen">>, 1.2}, 5),
                        ev({room, <<"bedroom">>, 0.5}, 120)]),   %% stale
    ?assertEqual(<<"kitchen">>, P#track_presence.room).

no_room_when_not_home_test() ->
    P = infer(phone(), [ev({room, <<"lounge">>, 1.0}, 5000), ev(gps_out(), 60)], prev(home, <<"lounge">>)),
    ?assertEqual(away, P#track_presence.macro),
    ?assertEqual(undefined, P#track_presence.room).

hysteresis_needs_consecutive_reports_test() ->
    Ev = [ev({room, <<"lounge">>, 3.0}, 5), ev({room, <<"kitchen">>, 1.0}, 1)],
    Obs = {obs, {room, <<"kitchen">>, 1.0}},
    P1 = infer(phone(), Ev, prev(home, <<"lounge">>), Obs),
    ?assertEqual(<<"lounge">>, P1#track_presence.room),
    ?assertEqual({<<"kitchen">>, 1}, P1#track_presence.pending),
    P2 = infer(phone(), Ev, P1, Obs),
    ?assertEqual(<<"kitchen">>, P2#track_presence.room),
    ?assertEqual(undefined, P2#track_presence.pending),
    ?assertEqual(?NOW, P2#track_presence.room_since).

hysteresis_margin_test() ->
    %% Kitchen is closer, but by less than room_margin_m: stay put.
    Ev = [ev({room, <<"lounge">>, 2.0}, 5), ev({room, <<"kitchen">>, 1.5}, 1)],
    Obs = {obs, {room, <<"kitchen">>, 1.5}},
    P1 = infer(phone(), Ev, prev(home, <<"lounge">>), Obs),
    P2 = infer(phone(), Ev, P1, Obs),
    ?assertEqual(<<"lounge">>, P2#track_presence.room),
    ?assertEqual(undefined, P2#track_presence.pending).

ticks_dont_confirm_a_room_test() ->
    Ev = [ev({room, <<"lounge">>, 3.0}, 5), ev({room, <<"kitchen">>, 1.0}, 1)],
    P1 = infer(phone(), Ev, prev(home, <<"lounge">>), {obs, {room, <<"kitchen">>, 1.0}}),
    P2 = infer(phone(), Ev, P1, tick),
    P3 = infer(phone(), Ev, P2, {obs, {lan, up}}),
    ?assertEqual(<<"lounge">>, P3#track_presence.room),
    ?assertEqual({<<"kitchen">>, 1}, P3#track_presence.pending).

stale_current_room_switches_immediately_test() ->
    Ev = [ev({room, <<"lounge">>, 1.0}, 120), ev({room, <<"kitchen">>, 2.0}, 1)],
    P = infer(phone(), Ev, prev(home, <<"lounge">>), {obs, {room, <<"kitchen">>, 2.0}}),
    ?assertEqual(<<"kitchen">>, P#track_presence.room).

%%--------------------------------------------------------------------
%% Sighting devices (Tiles)
%%--------------------------------------------------------------------

sighting_recent_is_home_test() ->
    P = infer(tile(), [ev({room, <<"lounge">>, 2.0}, 300)]),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(high, P#track_presence.confidence),
    ?assertEqual(<<"lounge">>, P#track_presence.room).

sighting_never_goes_unknown_or_away_test() ->
    %% Seen two days ago, GPS evidence irrelevant: "last seen home".
    P = infer(tile(), [ev({room, <<"lounge">>, 2.0}, 172800), ev(gps_out(), 60)], prev(home)),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(low, P#track_presence.confidence),
    ?assertEqual(<<"lounge">>, P#track_presence.room).

sighting_room_is_last_seen_without_hysteresis_test() ->
    Ev = [ev({room, <<"lounge">>, 0.5}, 600), ev({room, <<"kitchen">>, 4.0}, 60)],
    P = infer(tile(), Ev, prev(home, <<"lounge">>), {obs, {room, <<"kitchen">>, 4.0}}),
    ?assertEqual(<<"kitchen">>, P#track_presence.room).

sighting_keeps_room_across_restart_test() ->
    %% After a restart ETS holds only `prior': the last seen room must survive.
    Prev = (prev(home, <<"lounge">>))#track_presence{device = tile},
    P = infer(tile(), [ev({prior, home}, 30)], Prev),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(<<"lounge">>, P#track_presence.room).

beacon_forgets_room_across_restart_test() ->
    %% A beacon's room is a claim about *now*; with no fresh BLE it's unknown.
    P = infer(phone(), [ev({prior, home}, 30)], prev(home, <<"lounge">>)),
    ?assertEqual(home, P#track_presence.macro),
    ?assertEqual(undefined, P#track_presence.room).

sighting_never_seen_is_unknown_test() ->
    P = infer(tile(), []),
    ?assertEqual(unknown, P#track_presence.macro).

%%--------------------------------------------------------------------
%% Helpers
%%--------------------------------------------------------------------

changed_test() ->
    A = prev(home, <<"lounge">>),
    ?assert(track_infer:changed(undefined, A)),
    ?assertNot(track_infer:changed(A, A#track_presence{confidence = low, last_seen = 5})),
    ?assert(track_infer:changed(A, A#track_presence{room = <<"kitchen">>})),
    ?assert(track_infer:changed(A, A#track_presence{macro = away})).

distance_test() ->
    %% Brisbane CBD to Brisbane airport, ~13km.
    D = track_infer:distance_m(-27.4698, 153.0251, -27.3942, 153.1218),
    ?assert(D > 12000 andalso D < 14000).

%%--------------------------------------------------------------------
%% track:subject_status/1 -- placing an owner by its devices
%%--------------------------------------------------------------------

dev(Id) -> #track_device{id = Id, name = atom_to_binary(Id)}.
pres(Macro, Conf, Seen) -> #track_presence{macro = Macro, confidence = Conf, last_seen = Seen}.

subject_home_when_any_device_home_test() ->
    Phone = dev(phone), Laptop = dev(laptop),
    ?assertMatch({home, [Phone], 100},
                 track:subject_status([{Phone, pres(home, high, 100)},
                                       {Laptop, pres(away, high, 50)}])).

subject_probably_home_when_only_stale_test() ->
    Tile = dev(tile),
    ?assertMatch({probably_home, [Tile], 10}, track:subject_status([{Tile, pres(home, low, 10)}])).

subject_zone_beats_away_test() ->
    A = dev(a), B = dev(b),
    ?assertMatch({{zone, <<"work">>}, [A], 20},
                 track:subject_status([{A, pres({zone, <<"work">>}, high, 20)},
                                       {B, pres(away, high, 5)}])).

subject_unknown_and_unseen_test() ->
    A = dev(a),
    ?assertMatch({unknown, [], 7}, track:subject_status([{A, pres(unknown, none, 7)}])),
    ?assertMatch({unseen, [], undefined}, track:subject_status([{A, undefined}])),
    ?assertMatch({unseen, [], undefined}, track:subject_status([])).
