//// Where is one device? Pure functions only: no processes, no Mnesia, no
//// clock. track_engine gathers the evidence and the previous presence, calls
//// infer/6, and does all the writing; this module only decides. That split is
//// what lets the rules be unit-tested (test/track_infer_tests.erl) and lets
//// the raw log be replayed through them later.
////
//// Each device is inferred on its own. Nothing here combines devices: "the
//// phone is home" never becomes "Wade is home". That is a later layer.
////
//// Evidence is a list of {Key, ObservedAt, Observation}, holding the newest
//// observation per key -- one per room for BLE, one each for lan/bt/gps/zone/ha,
//// plus `prior', a placeholder seeded from the persisted presence at boot so a
//// restart doesn't instantly forget everything (see track_engine:init/1).
////
//// Erlang calls infer/6, changed/2, evidence_key/1 and defaults/0 with the
//// terms it always has (track.hrl records, observation tuples, the
//// track:timing/0 map); track_infer_ffi turns them into the types below and
//// back. The rules themselves are presence/6 and what it calls.

import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/pair
import gleam/string

/// A presence's `macro'.
pub type Place {
  Home
  Away
  AtZone(String)
  Unknown
}

pub type Confidence {
  High
  Low
  NoConfidence
}

/// The kinds of evidence behind a place, as in a presence's `evidence'.
pub type Source {
  Ble
  Bt
  Gps
  Ha
  Lan
  Geofence
}

/// A device's `presence': does its silence mean anything?
pub type Kind {
  Beacon
  Sighting
}

pub type Link {
  Up
  Down
}

pub type Crossing {
  Enter
  Exit
}

pub type Observation {
  InRoom(room: String, distance: Float)
  GpsFix(lat: Float, lon: Float, accuracy: Float)
  LanLink(Link)
  BtLink(Link)
  ZoneCrossing(zone: String, crossing: Crossing)
  HaState(String)
  Prior
  Unrecognised
}

pub type Evidence {
  Evidence(at: Int, observation: Observation)
}

/// Why inference is running: an observation arrived, or the timer.
pub type Event {
  Observed(Observation)
  Tick
}

/// The evidence slot an observation overwrites.
pub type Slot {
  RoomSlot(String)
  GpsSlot
  LanSlot
  BtSlot
  ZoneSlot
  HaSlot
  PriorSlot
}

pub type Zone {
  Zone(name: String, lat: Float, lon: Float, radius_m: Float)
}

pub type Config {
  Config(
    /// BLE report older than this is not "in the room"
    room_ttl_s: Int,
    /// a new room must be this much closer...
    room_margin_m: Float,
    /// ...for this many reports in a row
    room_confirm: Int,
    /// no local evidence this long before away is possible
    away_grace_s: Int,
    /// nothing at all this long -> unknown
    unknown_after_s: Int,
    /// sighting device seen within this -> confidently home
    sighting_ttl_s: Int,
    /// coarser GPS fixes are ignored
    gps_max_acc_m: Float,
    /// "home" first by convention
    zones: List(Zone),
  )
}

/// The parts of a presence inference decides. device and stay_start are
/// track_engine's, kept as they were.
pub type Presence {
  Presence(
    place: Place,
    room: Option(String),
    confidence: Confidence,
    since: Option(Int),
    room_since: Option(Int),
    last_seen: Option(Int),
    pending: Option(#(String, Int)),
    evidence: List(Source),
  )
}

pub type Classified {
  SaysHome(Source)
  SaysAway(Place, Source)
  SaysNothing
}

const earth_radius_m = 6_371_000.0

/// Every tunable, with its default. track:timing/0 overlays sys.config.
pub fn default_config() -> Config {
  Config(
    room_ttl_s: 30,
    room_margin_m: 1.0,
    room_confirm: 2,
    away_grace_s: 600,
    unknown_after_s: 3600,
    sighting_ttl_s: 900,
    gps_max_acc_m: 250.0,
    zones: [],
  )
}

// --- The Erlang API ------------------------------------------------------

/// default_config/0 as the map track:timing/0 overlays.
pub fn defaults() -> Dynamic {
  config_term(default_config())
}

/// infer(#track_device{}, Evidence, #track_presence{} | undefined,
/// {obs, Obs} | tick, Now, TimingMap) -> #track_presence{}.
pub fn infer(
  device: Dynamic,
  evidence: List(Dynamic),
  prev: Dynamic,
  event: Dynamic,
  now: Int,
  cfg: Dynamic,
) -> Dynamic {
  let record = prev_record(device, prev)
  presence(
    device_kind(device),
    list.map(evidence, evidence_entry),
    decode_presence(record),
    decode_event(event),
    now,
    config(cfg),
  )
  |> update_record(record, _)
}

/// Whether a presence change is a *transition* (closes a stay, emits an
/// event). Confidence, last_seen and hysteresis bookkeeping are not.
pub fn changed(prev: Dynamic, new: Dynamic) -> Bool {
  transition(maybe_presence(prev), decode_presence(new))
}

/// Which evidence slot an observation overwrites, as track_engine's ETS key.
pub fn evidence_key(obs: Dynamic) -> Dynamic {
  slot_term(slot(observation(obs)))
}

// --- The rules -----------------------------------------------------------

pub fn transition(old: Option(Presence), new: Presence) -> Bool {
  case old {
    None -> True
    Some(p) -> p.place != new.place || p.room != new.room
  }
}

pub fn slot(obs: Observation) -> Slot {
  case obs {
    InRoom(room, _) -> RoomSlot(room)
    GpsFix(..) -> GpsSlot
    LanLink(_) -> LanSlot
    BtLink(_) -> BtSlot
    ZoneCrossing(..) -> ZoneSlot
    HaState(_) -> HaSlot
    Prior -> PriorSlot
    // track:validate_obs/1 lets nothing else into the evidence table.
    Unrecognised -> panic as "no evidence slot for an unrecognised observation"
  }
}

pub fn presence(
  kind: Kind,
  evidence: List(Evidence),
  prev: Presence,
  event: Event,
  now: Int,
  cfg: Config,
) -> Presence {
  let classified =
    list.map(evidence, fn(e) { #(e.at, classify(e.observation, cfg)) })
  let home_ev =
    list.filter_map(classified, fn(c) {
      case c.1 {
        SaysHome(src) -> Ok(#(c.0, src))
        _ -> Error(Nil)
      }
    })
  let away_ev =
    list.filter_map(classified, fn(c) {
      case c.1 {
        SaysAway(place, src) -> Ok(#(c.0, place, src))
        _ -> Error(Nil)
      }
    })
  let last_home = newest(list.map(home_ev, pair.first))
  let last_any =
    evidence
    |> list.filter(fn(e) { says_where(e.observation, cfg) })
    |> list.map(fn(e) { e.at })
    |> newest
  let #(place, confidence, why) = case kind {
    Sighting -> place_sighting(home_ev, last_home, prev, now, cfg)
    Beacon -> place_beacon(home_ev, away_ev, last_home, last_any, prev, now, cfg)
  }
  let #(room, pending) = case place {
    Home -> room(kind, evidence, prev, event, now, cfg)
    _ -> #(None, None)
  }
  Presence(
    place:,
    room:,
    confidence:,
    evidence: why,
    pending:,
    since: since(prev.place, place, prev.since, now),
    room_since: since(prev.room, room, prev.room_since, now),
    last_seen: option.or(last_any, prev.last_seen),
  )
}

// --- Place: home / away / zone / unknown ---------------------------------

/// A beacon (phone, car) advertises continuously, so its silence means
/// something -- but only after away_grace_s, because Android drops Wi-Fi in
/// doze and BLE scans miss. Even then silence alone never produces `away':
/// that needs positive away evidence newer than the last home evidence.
fn place_beacon(
  home_ev: List(#(Int, Source)),
  away_ev: List(#(Int, Place, Source)),
  last_home: Option(Int),
  last_any: Option(Int),
  prev: Presence,
  now: Int,
  cfg: Config,
) -> #(Place, Confidence, List(Source)) {
  case last_home {
    Some(t) if now - t <= cfg.away_grace_s -> #(
      Home,
      High,
      fresh_sources(home_ev, now, cfg.away_grace_s),
    )
    _ ->
      case newest_away(away_ev, last_home, now, cfg.unknown_after_s) {
        Some(#(_, place, src)) -> #(place, High, [src])
        None -> hold(last_any, prev, now, cfg.unknown_after_s)
      }
  }
}

/// A sighting device (Tile) advertises intermittently, so not seeing it
/// proves nothing. It can be confidently home, or "last seen home", and never
/// away or unknown through silence.
fn place_sighting(
  home_ev: List(#(Int, Source)),
  last_home: Option(Int),
  prev: Presence,
  now: Int,
  cfg: Config,
) -> #(Place, Confidence, List(Source)) {
  case last_home {
    None ->
      case prev.place {
        Unknown -> #(Unknown, NoConfidence, [])
        place -> #(place, Low, prev.evidence)
      }
    Some(t) if now - t <= cfg.sighting_ttl_s -> #(
      Home,
      High,
      fresh_sources(home_ev, now, cfg.sighting_ttl_s),
    )
    Some(t) -> #(
      Home,
      Low,
      home_ev |> list.filter(fn(e) { e.0 == t }) |> list.map(pair.second) |> sources,
    )
  }
}

/// Nothing fresh either way: keep the last answer at low confidence until the
/// evidence is old enough that "unknown" is the honest answer.
fn hold(
  last_any: Option(Int),
  prev: Presence,
  now: Int,
  unknown_after: Int,
) -> #(Place, Confidence, List(Source)) {
  case last_any, prev.place {
    None, _ -> #(Unknown, NoConfidence, [])
    Some(t), _ if now - t > unknown_after -> #(Unknown, NoConfidence, [])
    _, Unknown -> #(Unknown, NoConfidence, [])
    _, place -> #(place, Low, prev.evidence)
  }
}

fn newest_away(
  away_ev: List(#(Int, Place, Source)),
  last_home: Option(Int),
  now: Int,
  unknown_after: Int,
) -> Option(#(Int, Place, Source)) {
  away_ev
  |> list.filter(fn(a) {
    now - a.0 <= unknown_after
    && case last_home {
      None -> True
      Some(home) -> a.0 > home
    }
  })
  |> newest_first(fn(a) { a.0 })
  |> list.first
  |> option.from_result
}

// --- Room ----------------------------------------------------------------

fn room(
  kind: Kind,
  evidence: List(Evidence),
  prev: Presence,
  event: Event,
  now: Int,
  cfg: Config,
) -> #(Option(String), Option(#(String, Int))) {
  case kind {
    Sighting -> room_sighting(evidence, prev)
    Beacon -> room_beacon(evidence, prev, event, now, cfg)
  }
}

/// Sighting devices: wherever it was last seen, however long ago. The age is
/// reported alongside (room_since / last_seen), so this is not a claim that
/// it's there now. With no room evidence held (after a restart, only `prior'
/// is), the last known room carries over rather than being forgotten.
fn room_sighting(
  evidence: List(Evidence),
  prev: Presence,
) -> #(Option(String), Option(#(String, Int))) {
  let rooms =
    list.filter_map(evidence, fn(e) {
      case e.observation {
        InRoom(room, _) -> Ok(#(e.at, room))
        _ -> Error(Nil)
      }
    })
  case newest_first(rooms, pair.first) {
    [#(_, room), ..] -> #(Some(room), None)
    [] -> #(prev.room, None)
  }
}

/// Beacons: nearest fresh node, with hysteresis so two adjacent nodes don't
/// flip-flop. The current room is kept unless a rival is closer by
/// room_margin_m for room_confirm consecutive BLE reports, or the current room
/// has gone stale.
fn room_beacon(
  evidence: List(Evidence),
  prev: Presence,
  event: Event,
  now: Int,
  cfg: Config,
) -> #(Option(String), Option(#(String, Int))) {
  let fresh =
    list.filter_map(evidence, fn(e) {
      case e.observation {
        InRoom(room, distance) if now - e.at < cfg.room_ttl_s ->
          Ok(#(room, distance))
        _ -> Error(Nil)
      }
    })
  case list.sort(fresh, fn(a, b) { float_compare(a.1, b.1) }) {
    [] -> #(None, None)
    [#(best, best_d), ..] -> {
      let current = list.find(fresh, fn(f) { Some(f.0) == prev.room })
      case current {
        Error(Nil) -> #(Some(best), None)
        Ok(#(cur, _)) if cur == best -> #(Some(cur), None)
        Ok(#(cur, cur_d)) if cur_d -. best_d >=. cfg.room_margin_m -> {
          let count = confirm_count(prev.pending, best, event)
          case count >= cfg.room_confirm, count {
            True, _ -> #(Some(best), None)
            False, 0 -> #(Some(cur), None)
            False, _ -> #(Some(cur), Some(#(best, count)))
          }
        }
        Ok(#(cur, _)) -> #(Some(cur), None)
      }
    }
  }
}

/// Only a BLE report advances the count; a LAN poll or a timer tick re-running
/// inference mustn't confirm a room switch on its own.
fn confirm_count(
  pending: Option(#(String, Int)),
  best: String,
  event: Event,
) -> Int {
  let ble = case event {
    Observed(InRoom(..)) -> True
    _ -> False
  }
  case pending, ble {
    Some(#(room, n)), True if room == best -> n + 1
    Some(#(room, n)), False if room == best -> n
    _, True -> 1
    _, False -> 0
  }
}

// --- Classifying observations --------------------------------------------

pub fn classify(obs: Observation, cfg: Config) -> Classified {
  case obs {
    InRoom(..) -> SaysHome(Ble)
    LanLink(Up) -> SaysHome(Lan)
    LanLink(Down) -> SaysNothing
    BtLink(Up) -> SaysHome(Bt)
    BtLink(Down) -> SaysNothing
    ZoneCrossing(name, Enter) ->
      case is_home(name) {
        True -> SaysHome(Geofence)
        False -> SaysAway(AtZone(name), Geofence)
      }
    // Leaving home says "away"; leaving anywhere else says nothing useful.
    ZoneCrossing(name, Exit) ->
      case is_home(name) {
        True -> SaysAway(Away, Geofence)
        False -> SaysNothing
      }
    GpsFix(lat, lon, accuracy) ->
      case accuracy <=. cfg.gps_max_acc_m && cfg.zones != [] {
        False -> SaysNothing
        True ->
          case
            list.find(cfg.zones, fn(z) {
              distance_m(lat, lon, z.lat, z.lon) <=. z.radius_m
            })
          {
            Error(Nil) -> SaysAway(Away, Gps)
            Ok(zone) ->
              case is_home(zone.name) {
                True -> SaysHome(Gps)
                False -> SaysAway(AtZone(zone.name), Gps)
              }
          }
      }
    HaState("home") -> SaysHome(Ha)
    HaState("not_home") -> SaysAway(Away, Ha)
    HaState("unknown") | HaState("unavailable") -> SaysNothing
    HaState(zone) -> SaysAway(AtZone(zone), Ha)
    Prior | Unrecognised -> SaysNothing
  }
}

/// Does this observation say anything about where the device is? `lan down'
/// does not (a sleeping phone), nor does garbage; `prior' does, in that the
/// device was somewhere known at that time.
fn says_where(obs: Observation, cfg: Config) -> Bool {
  case obs {
    Prior -> True
    _ -> classify(obs, cfg) != SaysNothing
  }
}

fn is_home(name: String) -> Bool {
  string.lowercase(name) == "home"
}

/// Haversine. Accurate to well under a metre at geofence scale.
pub fn distance_m(lat1: Float, lon1: Float, lat2: Float, lon2: Float) -> Float {
  let rad = pi() /. 180.0
  let dlat = { lat2 -. lat1 } *. rad
  let dlon = { lon2 -. lon1 } *. rad
  let a =
    square(sin(dlat /. 2.0))
    +. cos(lat1 *. rad) *. cos(lat2 *. rad) *. square(sin(dlon /. 2.0))
  2.0 *. earth_radius_m *. atan2(sqrt(a), sqrt(1.0 -. a))
}

// --- Helpers -------------------------------------------------------------

fn newest(times: List(Int)) -> Option(Int) {
  list.max(times, int.compare) |> option.from_result
}

/// Newest first by At; among equals, the later in the list first.
fn newest_first(items: List(a), at: fn(a) -> Int) -> List(a) {
  items |> list.sort(fn(a, b) { int.compare(at(a), at(b)) }) |> list.reverse
}

fn fresh_sources(
  home_ev: List(#(Int, Source)),
  now: Int,
  ttl: Int,
) -> List(Source) {
  home_ev
  |> list.filter(fn(e) { now - e.0 <= ttl })
  |> list.map(pair.second)
  |> sources
}

/// Distinct, in the order of their Erlang names (ble, bt, gps, ha, lan,
/// zone), as the evidence lists have always been.
fn sources(sources: List(Source)) -> List(Source) {
  sources
  |> list.unique
  |> list.sort(fn(a, b) { int.compare(source_rank(a), source_rank(b)) })
}

fn source_rank(source: Source) -> Int {
  case source {
    Ble -> 0
    Bt -> 1
    Gps -> 2
    Ha -> 3
    Lan -> 4
    Geofence -> 5
  }
}

fn since(old: a, new: a, since: Option(Int), now: Int) -> Option(Int) {
  case old == new, since {
    True, None -> Some(now)
    True, _ -> since
    False, _ -> Some(now)
  }
}

fn square(x: Float) -> Float {
  x *. x
}

fn float_compare(a: Float, b: Float) -> order.Order {
  case a <. b, a >. b {
    True, _ -> order.Lt
    _, True -> order.Gt
    _, _ -> order.Eq
  }
}

@external(erlang, "math", "pi")
fn pi() -> Float

@external(erlang, "math", "sin")
fn sin(x: Float) -> Float

@external(erlang, "math", "cos")
fn cos(x: Float) -> Float

@external(erlang, "math", "atan2")
fn atan2(y: Float, x: Float) -> Float

@external(erlang, "math", "sqrt")
fn sqrt(x: Float) -> Float

// --- Erlang terms, converted in track_infer_ffi --------------------------

@external(erlang, "track_infer_ffi", "device_kind")
fn device_kind(device: Dynamic) -> Kind

@external(erlang, "track_infer_ffi", "prev_record")
fn prev_record(device: Dynamic, prev: Dynamic) -> Dynamic

@external(erlang, "track_infer_ffi", "presence")
fn decode_presence(record: Dynamic) -> Presence

@external(erlang, "track_infer_ffi", "maybe_presence")
fn maybe_presence(record: Dynamic) -> Option(Presence)

@external(erlang, "track_infer_ffi", "update")
fn update_record(record: Dynamic, presence: Presence) -> Dynamic

@external(erlang, "track_infer_ffi", "evidence")
fn evidence_entry(entry: Dynamic) -> Evidence

@external(erlang, "track_infer_ffi", "event")
fn decode_event(event: Dynamic) -> Event

@external(erlang, "track_infer_ffi", "observation")
fn observation(obs: Dynamic) -> Observation

@external(erlang, "track_infer_ffi", "config")
fn config(cfg: Dynamic) -> Config

@external(erlang, "track_infer_ffi", "config_term")
fn config_term(cfg: Config) -> Dynamic

@external(erlang, "track_infer_ffi", "slot_term")
fn slot_term(slot: Slot) -> Dynamic
