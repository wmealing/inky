-module(track_infer_ffi).

%% track_infer's boundary: the Erlang terms track_engine and track use
%% (track.hrl records, observation tuples, the track:timing/0 map) to the
%% Gleam types in gleam/src/track_infer.gleam, and back. It lives here, not in
%% the Gleam package, because it needs track.hrl.
%%
%% Every atom that reaches Mnesia or ETS is written out here rather than
%% left to how Gleam names its constructors, so renaming one in Gleam can't
%% change what's stored. The Gleam side of each clause is that type's
%% Erlang form: {snake_case_constructor, Field...} in declaration order, a
%% bare atom without fields, none | {some, X} for an Option.

-include("track.hrl").

-export([device_kind/1, prev_record/2, presence/1, maybe_presence/1, update/2,
         evidence/1, event/1, observation/1, config/1, config_term/1, slot_term/1]).

device_kind(#track_device{presence = sighting}) -> sighting;
device_kind(#track_device{}) -> beacon.

prev_record(#track_device{id = Id}, undefined) -> #track_presence{device = Id};
prev_record(_Device, #track_presence{} = P) -> P.

maybe_presence(undefined) -> none;
maybe_presence(#track_presence{} = P) -> {some, presence(P)}.

presence(#track_presence{macro = M, room = R, confidence = C, since = S, room_since = RS,
                         last_seen = L, pending = Pe, evidence = E}) ->
    {presence, place(M), option(R), confidence(C), option(S), option(RS), option(L),
     option(Pe), [source(X) || X <- E]}.

update(P, {presence, M, R, C, S, RS, L, Pe, E}) ->
    P#track_presence{macro = place_term(M), room = undefined(R),
                     confidence = confidence_term(C), since = undefined(S),
                     room_since = undefined(RS), last_seen = undefined(L),
                     pending = undefined(Pe), evidence = [source_term(X) || X <- E]}.

evidence({_Key, At, Obs}) -> {evidence, At, observation(Obs)}.

event(tick) -> tick;
event({obs, Obs}) -> {observed, observation(Obs)}.

%% What track:validate_obs/1 lets through; numbers may be integers.
observation({room, R, D}) -> {in_room, R, float(D)};
observation({gps, Lat, Lon, Acc}) -> {gps_fix, float(Lat), float(Lon), float(Acc)};
observation({lan, S}) when S =:= up; S =:= down -> {lan_link, S};
observation({bt, S}) when S =:= up; S =:= down -> {bt_link, S};
observation({zone, N, D}) when D =:= enter; D =:= exit -> {zone_crossing, to_bin(N), D};
observation({ha_state, S}) when is_binary(S) -> {ha_state, S};
observation({prior, _}) -> prior;
observation(_) -> unrecognised.

%% The timing map over the defaults; zones as {Name, Lat, Lon, RadiusM}.
config(Cfg0) ->
    C = maps:merge(track_infer:defaults(), Cfg0),
    {config, int(maps:get(room_ttl_s, C)), float(maps:get(room_margin_m, C)),
     int(maps:get(room_confirm, C)), int(maps:get(away_grace_s, C)),
     int(maps:get(unknown_after_s, C)), int(maps:get(sighting_ttl_s, C)),
     float(maps:get(gps_max_acc_m, C)),
     [{zone, to_bin(N), float(La), float(Lo), float(R)} || {N, La, Lo, R} <- maps:get(zones, C)]}.

config_term({config, RoomTtl, Margin, Confirm, Grace, UnknownAfter, SightingTtl, MaxAcc, Zones}) ->
    #{room_ttl_s => RoomTtl, room_margin_m => Margin, room_confirm => Confirm,
      away_grace_s => Grace, unknown_after_s => UnknownAfter,
      sighting_ttl_s => SightingTtl, gps_max_acc_m => MaxAcc,
      zones => [{N, La, Lo, R} || {zone, N, La, Lo, R} <- Zones]}.

slot_term({room_slot, R}) -> {room, R};
slot_term(gps_slot) -> gps;
slot_term(lan_slot) -> lan;
slot_term(bt_slot) -> bt;
slot_term(zone_slot) -> zone;
slot_term(ha_slot) -> ha;
slot_term(prior_slot) -> prior.

place(home) -> home;
place(away) -> away;
place(unknown) -> unknown;
place({zone, Name}) -> {at_zone, Name}.

place_term({at_zone, Name}) -> {zone, Name};
place_term(P) when P =:= home; P =:= away; P =:= unknown -> P.

confidence(high) -> high;
confidence(low) -> low;
confidence(none) -> no_confidence.

confidence_term(no_confidence) -> none;
confidence_term(C) when C =:= high; C =:= low -> C.

source(zone) -> geofence;
source(S) when S =:= ble; S =:= bt; S =:= gps; S =:= ha; S =:= lan -> S.

source_term(geofence) -> zone;
source_term(S) -> S.

option(undefined) -> none;
option(X) -> {some, X}.

undefined(none) -> undefined;
undefined({some, X}) -> X.

int(N) when is_integer(N) -> N;
int(N) when is_float(N) -> round(N).

to_bin(B) when is_binary(B) -> B;
to_bin(A) when is_atom(A) -> atom_to_binary(A);
to_bin(L) when is_list(L) -> unicode:characters_to_binary(L).
