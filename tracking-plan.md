
# Tracking plan

Status: **Phase T1 implemented, plus auto-discovery** (see *Implementation notes* and
*Auto-discovery* at the end for where the build differs from the text below). T2–T5
not started. Mark any new open question with
**[decide]**.

## Goal

Know where each tracked **device** is, at two levels:
- **Macro:** `home` / `away` / `{zone, Name}` / `unknown`
- **Micro:** which room, when at home

Keep a queryable history of where each device has been. Make it available to the LLM
as a tool ("where's the dog's tag?", "when did Wade's phone get home?") and to Telegram
as edge-triggered notifications (arrived / left).

**Devices first, people later (decided).** In this phase, every device is just an
*indicator* of its own location. A phone being home means the phone is home, not that
Wade is. Working out where a *person, pet or vehicle* is from their devices (phone left
on the charger, keys in the car, Tile on the dog) is a separate inference layer that Wade
will help design later, from real device history. Subjects exist now only as owners
that group devices together and control access. Inferring *what they are doing* is
later again, but the data model leaves room for both.

Everything runs in Erlang inside inky. External programs only produce raw signals
(ESPresense firmware, the OwnTracks app, Home Assistant). They never decide anything.

## Non-goals (for this phase)
- Device control (TV, programs). The `device` record has a `capabilities` slot reserved
  for it.
- Activity inference ("watching TV").
- Camera / Frigate person detection. It slots in later as one more source.
- Multi-node replication. The design keeps it possible (Mnesia), but it isn't built.

## Concepts

| Term | Meaning |
|---|---|
| **subject** | An owner of devices: `person`, `pet`, `vehicle`. Has a name and an optional Telegram username. **This phase doesn't infer a subject's location**: it groups devices and controls who can see what. |
| **device** | Something that produces signals, belonging to one subject: phone, Tile, collar tag, car, NUC, laptop. Has one or more *identifiers*. |
| **identifier** | How a source names a device: `{mac, Bin}`, `{ip, Bin}`, `{ble, EspresenseId}`, `{owntracks, User, Dev}`, `{ha, EntityId}`. |
| **observation** | One normalised piece of evidence from a source: `{room, Room, DistanceM}`, `{gps, Lat, Lon, AccM}`, `{lan, up \| down}`, `{zone, Name, enter \| exit}`, `{ha_state, State}`. |
| **presence** | Current inferred location of a **device**: macro, room, confidence, since, and which evidence decided it. |
| **stay** | A closed or open interval: device D was at place/room P from T1 to T2. This is the history. It is far more compact than raw observations and answers "where was D yesterday", and it's the raw material for the later subject inference. |

## Data sources

| Source | Module | Transport | Gives | Covers |
|---|---|---|---|---|
| LAN scan | `track_lan` | `ping` + ARP table (`arp -an` on macOS, `ip neigh` on Linux) via `os:cmd`, timeout-bounded | `{lan, up\|down}` per MAC/IP | phones on Wi-Fi, NUC, laptop, car (if it joins Wi-Fi) |
| Bluetooth scan | `track_bt` | `bluetoothctl` scan (BlueZ, Linux) as a port, `info` mid-scan for RSSI and address type | `{bt, up\|down}` per `{bt, Mac}` | TVs, speakers, cars, anything with a public or static BLE/classic address; not phones (rotating addresses) |
| ESPresense | `track_espresense` | MQTT `espresense/devices/<id>/<room>` | `{room, Room, Distance}` | phones (BLE), collar tag, Tiles (fixed ID but intermittent, see *Sighting devices* below), car BLE |
| OwnTracks | `track_owntracks` | MQTT `owntracks/<user>/<device>` (free software Android app) | `{gps, ...}`, `{zone, ..., enter\|exit}` from `transition` messages | phones away from home |
| Home Assistant (optional) | `track_ha` | HA WebSocket API over `gun` (already a dependency), `subscribe_events` `state_changed` filtered to configured entities | `{ha_state, ...}` | anything only HA reaches: companion app sensors, Nest, car Bluetooth connection |
| **Erlang native** | `track_erl` | plain Erlang messages, local or over distribution | any observation | other BEAM nodes (the NUC, the laptop), other inky processes, AtomVM on an ESP32, the shell |

MQTT is one way in, not the only one. Every source ends up calling the same
`track_engine:observe/3` with an already-normalised observation, and the engine doesn't
know or care which transport it came through.

JSON decoding uses OTP 27's built-in `json` module, so no new dependency.

### MQTT client: `emqtt`
`track_mqtt` wraps the `emqtt` hex package: it connects, subscribes to the configured
topics, and on each `{publish, #{topic := T, payload := P}}` message hands off to the
decoder for that topic prefix (`track_espresense`, `track_owntracks`). It reconnects
with backoff: `emqtt` is started *linked* but not under its own supervisor, so
`track_mqtt` traps exits and reconnects on `'EXIT'`, rather than crashing and burning the
source supervisor's restart budget during a broker outage.

Build note: `emqtt` pulls in `quicer` (a native QUIC library built with cmake) unless
it's built without it. We only need TCP, so set `BUILD_WITHOUT_QUIC=1` (in the
environment, or via a `rebar.config` `overrides` entry so a fresh checkout builds
without remembering it) and pin the version in `rebar.lock`. Add `emqtt` to
`inky.app.src` `applications` and to the relx release list. That's the same rule as
`gun` (see CLAUDE.md), so it starts in the right order.

### Erlang-native input: `track_erl`
This is a registered process (`track_inbox`) that accepts plain messages and is the
in-BEAM counterpart of an MQTT topic:

```erlang
%% from anywhere on this node
track:observe({mac, <<"aa:bb:...">>}, {lan, up}).

%% from another node in the cluster (same cookie)
{track_inbox, 'inky@laptop'} ! {observe, {ble, <<"tile:abcd">>}, {room, <<"lounge">>, 2.1}}.
{track_inbox, 'inky@laptop'} ! {observe, Ident, Obs, ObservedAtSeconds}.   %% with source timestamp
```

- `track_inbox` also joins the `pg` group `track_inputs`. A remote node doesn't need to
  know which node is running inky: it calls `pg:get_members(track_inputs)` and sends to
  whatever it finds. That's how the NUC (or several nodes) can report in without
  hard-coded node names.
- Each message is **validated** (known identifier type, well-formed observation,
  timestamp not in the future) before it goes to the engine. Bad messages are counted
  and logged once, never crash anything. `track_sensor` reports the counts.
- It tags the observation with `source => {erl, node(From)}`, so history and the sensor
  can tell which node reported it.
- `track:observe/2,3` is a thin function wrapper that sends the same message, so local
  code and the shell use the same path.
- **Security:** decided: plain distribution, no TLS. Distributed Erlang means full
  trust, so any node holding the cookie can run arbitrary code on inky, not just send
  observations. That's accepted for a home LAN of nodes we own. Use a non-default
  cookie, and revisit (`-proto_dist inet_tls`) before adding a node you don't fully
  control.
- An ESP32 running **AtomVM** could talk to this directly instead of using MQTT/
  ESPresense. That's optional and later, but it's the reason this path exists as a
  first-class source and not just a test hook.

### Sighting devices (Tiles)
Tiles advertise a fixed BLE ID, but intermittently. A Tile sitting in the lounge can
go minutes without being seen. So a device can be marked `presence => sighting` (vs the
default `presence => beacon`):
- A sighting is **positive-only**. Seeing it proves the device was there at that time.
  *Not* seeing it proves nothing, and never contributes to `away` or `unknown`.
- It gets a longer freshness window (`sighting_ttl_s`, default 900) and **no room
  hysteresis**: its room is "last seen in X, N minutes ago", reported with that age.
- A sighting device's macro state can be `home` (recently sighted) or `last seen home
  at T`, but never a confident `away`. The tool and notifications say so honestly.

## Architecture

```
inky_sup
 ├─ inky, ollama_worker, message_user, fact_sup, inky_sensor_sup   (existing)
 └─ track_sup            one_for_one, own restart budget (like fact_sup)
     ├─ track_store      Mnesia schema/tables, seeds config, query API
     ├─ track_engine     fuses observations -> presence, writes stays, emits events
     ├─ track_notify     subscribes to events, sends Telegram via message_user
     └─ track_source_sup one_for_one {10, 60}, transient — one child per enabled source
         ├─ track_erl    registered track_inbox, in pg group track_inputs (always on)
         ├─ track_lan
         ├─ track_mqtt   emqtt client -> track_espresense / track_owntracks decoders
         └─ track_ha     (only if configured)
```

- **`track_source` behaviour**: `name/0`, `start_link/1`, plus a convention that every
  source normalises its input and calls `track_engine:observe(Ident, Obs, Meta)`, which
  is a cast. `Meta` carries `source` and `observed_at`. Sources are discovered the same way as sensors and tools, filtered by which
  ones have config. A source with missing hardware or broker crash-loops on its own
  budget and never touches the bot.
- **Events** go out through OTP **`pg`** (group `track_events`):
  `{track, {device, Id}, {macro, Old, New}}` and `{track, {device, Id}, {room, Old, New}}`.
  The `{device, _}` tag leaves room for `{subject, _}` events once subject inference
  exists, on the same group.
  `track_notify` is the first subscriber. Later announcements and automations join the
  same group with no engine changes.
- **`track_sensor`** (an `inky_sensor`): source health, i.e. MQTT connected, last message
  per source, per-ESPresense-node silence. It uses the usual edge-triggered alerts, e.g.
  "kitchen node silent 10 min", "MQTT disconnected".
- **`track_tool`** (an `inky_tool`, `interpret() -> true`): `where_is` with args
  `subject` or `device` (optional, default: everything the asker may see), `history`
  (bool), `since`. It answers per device, grouped by owner, e.g. "Wade: phone in lounge
  (2 min ago), keys Tile last seen home 12 min ago". It reports device locations and
  does **not** claim where a person is. It matches on "where", "who's home", "home?",
  room names, and subject/device names.

## Storage (Mnesia)

Mnesia dir: `data/mnesia`, set via `{mnesia, [{dir, "data/mnesia"}]}` in sys.config.
`data/` is already gitignored. First boot: mnesia starts with a RAM schema,
`track_store:init/1` calls `mnesia:change_table_copy_type(schema, node(), disc_copies)`,
creates any missing tables, then `mnesia:wait_for_tables/2`. This avoids the
stop/create_schema/start dance.

| Table | Type | Key | Notes |
|---|---|---|---|
| `track_subject` | disc_copies, set | subject id (atom) | Re-seeded from sys.config on every boot. Config is the source of truth, so editing config and restarting (or `reload`) is how you add people. |
| `track_device` | disc_copies, set | device id | owner subject, kind, presence (`beacon`/`sighting`), notify, capabilities (reserved) |
| `track_ident` | disc_copies, set | `{Type, Value}` | → device id. O(1) lookup from a raw observation. |
| `track_place` | disc_copies, set | place id | zones `{lat, lon, radius_m}`, rooms (ESPresense room id → display name, optional speaker for later) |
| `track_presence` | disc_copies, set | device id | current state; survives restart so we don't re-announce everything on boot |
| `track_stay` | disc_only_copies, set | `{DeviceId, StartTs}` | `place`, `room`, `start`, `stop` (`undefined` = open), `activity` (reserved), `evidence` summary. Secondary index on `place`. |

**Raw observations are not stored in Mnesia.** ESPresense publishes every few seconds
per device per node, which would swamp it. Instead:
- Latest evidence per `{device, source}` lives in an **ETS** table owned by
  `track_engine`, which is what fusion reads.
- A raw audit trail goes to a **`disk_log` wrap log** (`data/track_raw.LOG`,
  size-bounded by `raw_log_mb`). Decided: keep it. Every observation is written there
  before fusion, as `{ObservedAt, Source, Ident, Obs}`, so thresholds can be retuned
  offline, and the later subject inference can be developed by replaying real data
  through `track_infer`. Reading it back is `disk_log:chunk/2`; a `track:replay/1`
  helper feeds a time range back through the pure inference.

Retention: decided: **keep stays forever** for now. There's no pruning timer.
`stays_days` stays in config with default `infinity`, so pruning can be turned on later
without a code change. Size check: `track_stay` is `disc_only_copies`, which is DETS
underneath, with a 2GB limit per table. A stay is roughly 200 bytes, so that's on the
order of ten million stays, which is decades at household scale. `track_sensor` reports
the table's file size and alerts at `stay_size_alert_mb` (default 1536, same as
`fact_sensor`), so we get warned long before the limit.

## Inference rules (`track_infer`, pure functions)

Fusion lives in a pure module, so it can be unit-tested with eunit and has no processes
in the way: `infer(Device, Evidence, Now, Cfg) -> Presence`. Each device is inferred
**independently**. Nothing in this phase combines devices.

1. **Room** (BLE): among fresh reports (`< room_ttl_s`, default 30 s), pick the room with
   the smallest distance. Apply **hysteresis**: switch only if the new room is closer by
   `room_margin_m` (default 1.0) for `room_confirm` consecutive reports (default 2),
   **or** the current room has gone stale. This stops two adjacent nodes flip-flopping.
2. **Macro home**: any fresh positive local evidence for this device, meaning a BLE
   report, LAN up, OwnTracks home-zone enter, or HA `home`. A phone seen by both
   ESPresense and the LAN scan is one device with two identifiers, not two devices.
   **Positive local evidence beats GPS.**
3. **Macro away**: there is no local evidence for `away_grace_s` (default 600 s; Android
   Wi-Fi doze makes LAN-down alone unreliable), **and** at least one of: OwnTracks
   position outside the home radius with acceptable accuracy, a home-zone exit, or HA
   `not_home`. A named OwnTracks zone becomes `{zone, Name}`.
4. **Unknown**: all evidence older than `unknown_after_s` (default 3600). We never
   *guess* away from silence alone.
5. **No device weighting (decided).** There are no primary or secondary devices:
   every device is an equal indicator of its *own* location. Combining a subject's
   devices into "where is Wade" is the later subject-inference phase.
6. **Sighting devices** (`presence => sighting`, e.g. Tiles) follow the positive-only
   rules above: they can add `home` and a last-seen room, but their absence counts for
   nothing.
7. Every change of a device's macro or room closes its open stay, opens a new one, updates
   `track_presence` (one Mnesia transaction), and publishes a `pg` event.

## Notifications (`track_notify`)

- Per **device**, `notify => [arrive, leave]` (default `[]`, so you opt devices in).
  Messages name the device and its owner, e.g. "Wade's phone arrived home". They don't
  claim the person did. Once subject inference exists, notifications can move to
  subjects.
- Room changes are never sent to Telegram (too chatty). They are only events and history.
- No quiet hours (decided): notifications go out any time. There's still a minimum
  interval per device (`notify_min_interval_s`, default 300) so a flapping macro
  state can't spam the chat.
- Startup: compare against the persisted `track_presence` and announce nothing until the
  first fusion after `room_ttl_s` has passed.

## Configuration (sys.config sketch)

```erlang
{mnesia, [{dir, "data/mnesia"}]},
{inky, [ ...existing...,
  {track, [
    {subjects, [#{id => wade, kind => person, name => <<"Wade">>,
                  telegram => <<"wmealing">>, admin => true},
                #{id => athene, kind => person, name => <<"Athene">>},
                #{id => dog,  kind => pet,     name => <<"the dog">>},
                #{id => car,  kind => vehicle, name => <<"the car">>}]},
    {devices,  [#{id => wade_phone, subject => wade, kind => phone,
                  notify => [arrive, leave],
                  ids => [{mac, <<"aa:bb:cc:dd:ee:ff">>}, {ip, <<"192.168.1.20">>},
                          {ble, <<"phone:wade">>}, {owntracks, <<"wade">>, <<"pixel">>}]},
                #{id => dog_tag, subject => dog, kind => tile,
                  presence => sighting,                 %% intermittent: positive-only
                  ids => [{ble, <<"tile:xxxxxxxx">>}]}]},
    {zones,    [#{id => home, lat => -27.47, lon => 153.02, radius_m => 150}]},
    {rooms,    #{<<"lounge">> => <<"Lounge">>, <<"kitchen">> => <<"Kitchen">>}},
    {mqtt,     [{host, "nuc.local"}, {port, 1883}, {username, <<>>}, {password, <<>>},
                {topics, [<<"espresense/devices/#">>, <<"owntracks/#">>]}]},
    {lan,      [{interval, 60000}]},
    {erl,      [{pg_group, track_inputs}]},             %% always on; plain-message input
    {ha,       [{url, "ws://nuc.local:8123/api/websocket"}, {token, <<"...">>},
                {entities, #{<<"device_tracker.pixel">> => wade_phone}}]},   %% omit to disable
    {timing,   [{room_ttl_s, 30}, {room_margin_m, 1.0}, {room_confirm, 2},
                {away_grace_s, 600}, {unknown_after_s, 3600}, {sighting_ttl_s, 900}]},
    {notify,   [{min_interval_s, 300}]},
    {retention,[{stays_days, infinity}, {raw_log_mb, 100}, {stay_size_alert_mb, 1536}]}
  ]}
]}
```

## Phases

**Phase T1: core, no new hardware**
`track.hrl`, `track_sup`, `track_store` (Mnesia), `track_infer` + eunit, `track_engine`,
`track_erl` (Erlang-native input, `track:observe/2,3`), `track_lan`, `track_tool`,
`track_sensor`. Wire
`track_sup` into `inky_sup`, add `mnesia` to `inky.app.src` `applications` and the relx
release list, and add the config to `sys.config.example`.
*Done when:* phones on Wi-Fi show home/away, a message sent from a second node
(`erl -sname probe`) moves a device, and "what's home?" works over Telegram.

**Phase T2: MQTT, ESPresense, OwnTracks**
`track_mqtt` (`emqtt` dependency, built without QUIC), `track_espresense`, `track_owntracks` decoders, room hysteresis
and Tile sighting rules live. Requires the ESP32 to be flashed and Mosquitto running on the NUC.
*Done when:* "which room is the dog's tag in?" is answered correctly.

**Phase T3: notifications and history**
`track_notify` (`pg` subscriber), arrive/leave messages, `where_is` history queries
("when did Wade's phone get home yesterday"), `disk_log` raw trail and
`track:replay/1`. No pruning, since history is kept forever.

**Phase T4: Home Assistant bridge (optional)**
`track_ha` over `gun` WebSocket, entity → device mapping.

**Phase T5: subject inference (with Wade)**
Design it from real stay history and the raw log once there's enough of it. Which
device combinations mean a person, pet or vehicle is where (phone on charger + keys
gone + car away = Wade out)? It lands as a second pure module (`track_subject_infer`)
that consumes device presence and emits `{subject, _}` events and stays. Nothing in
T1–T4 has to change for it.

**Later:** activity inference (fill `stay.activity` from device states), Frigate person
events as a source, replicate Mnesia to the NUC node, room-aware announcements as a
second `pg` subscriber.

## Testing
- `rebar3 eunit` for `track_infer`: hysteresis, away grace, unknown, two identifiers
  folding into one device, sighting devices never producing `away`, and positive local
  evidence overriding GPS. This would be the first test
  suite in the repo.
- Cross-node: start `erl -sname probe -setcookie ...`, `net_adm:ping('inky@host')`,
  then send to `pg:get_members(track_inputs)`. Malformed messages get counted by
  `track_sensor` and don't crash anything.
- `rebar3 shell`, then `track:observe({mac, <<"...">>}, {lan, up})` and watch
  `track_store:presence/0` and the `pg` events.
- Telegram: "what's home?", "where is the dog's tag?".
- Kill `track_mqtt` / unplug the broker: the bot keeps answering and `track_sensor` alerts.

## Privacy and access
This tracks other household members. Subjects only exist if they're listed in config.
History is kept forever (see Storage), so it builds up a long location record for
everyone listed.

Who can see what (decided):
- A subject with `admin => true` (Wade) can see **every device's** current location
  and history.
- Any other subject can see **only devices they own**. `track_tool` resolves the asking
  Telegram username to a subject and filters by device owner before anything reaches
  the model, so the LLM never sees rows it shouldn't repeat.
- Today `validate:for/1` only lets `wmealing` talk to the bot at all, so only the admin
  path matters for now. Athene's access, including whether she sees anyone else and
  what gets tracked for her, is deliberately left for her to decide later. For now she's
  just a subject with no Telegram username and no notifications.

## Files touched (when implemented)
New: `src/track*.erl`, `src/track.hrl`, `test/track_infer_tests.erl`.
Modified: `src/inky_sup.erl`, `src/inky.app.src`, `rebar.config` (`emqtt` dep with
`BUILD_WITHOUT_QUIC`, relx `mnesia` + `emqtt`),
`config/sys.config.example`, `CLAUDE.md` (architecture section).

## Implementation notes (T1)

Where the build differs from the plan above, and why:

- **`pg` scope is `track`, not the default scope.** The default scope only exists when
  kernel's `start_pg` is set. `track_sup` starts its own scope instead. A remote node
  calls `pg:start(track)` once, then `pg:get_members(track, track_inputs)`. Events are
  `pg:join(track, track_events, self())`.
- **Mnesia is started by `track_store`, not listed in `inky.app.src`.** That lets the
  directory default to `data/mnesia/<node name>`. A schema belongs to the node that made
  it, so `rebar3 shell` (`nonode@nohost`) and the release (`inky@host`) get separate
  databases instead of one refusing to start. Run `rebar3 shell --sname inky` to share
  the release's database, or set `{mnesia, [{dir, ...}]}`. relx includes `{mnesia, load}`.
- **The raw log arrived in T1, not T3.** Raw data not recorded now can't be recovered
  later, and T5 depends on it. `track:replay/1` is still T3.
- **`track_infer:infer/6`** also takes the previous presence (for hysteresis and
  `since`) and the triggering event (only a BLE report advances the room-confirm count;
  ticks and LAN polls don't).
- **Attribution in `track_erl`.** A bare `!` doesn't carry the sender, so messages may be
  `{observe, Ident, Obs, #{from => node(), observed_at => T}}`. `track:observe/2,3`
  fills in `from`.
- **Restarts.** At boot the engine seeds each device's last known location as `prior`
  evidence. Devices keep their state (at low confidence) instead of all flipping to
  unknown on the first tick. A beacon's room is dropped, because it's a claim about now;
  a sighting device's last room is kept.
- **Never-seen devices** get no presence row, stay or event until something is observed.
- **`track_tool` access.** `inky_tool:dispatch/1` isn't told who is asking, so the tool
  uses the admin view (`render(all, _)`). The non-admin filter exists
  (`render(#track_subject{}, _)`) but nothing calls it yet. The asker must be wired
  through before `validate:for/1` admits a second user.
- **LAN limits.** A MAC-only device is found only while its IP is in the ARP cache, so
  give an IP (DHCP reservation) too. An IP that answers but whose ARP MAC belongs to a
  different configured device is skipped rather than credited to the wrong device.

Verified: `rebar3 eunit` (36 tests). Live run on a distributed node:
- LAN detection by IP and by MAC via ARP
- a peer node reporting over `pg`/distribution
- malformed messages rejected and counted
- events reaching subscribers
- stays and the raw log written
- tool output with admin and non-admin views
- restart without spurious transitions
- full `inky` app boot and stop
- `rebar3 release`

## Auto-discovery (added after T1)

Configuring devices is optional: inky tracks everything it can find, and config
only gives a device an owner and a name.

- **LAN sweep.** Each poll, `track_lan` sends one UDP datagram to every address in each
  local IPv4 subnet (auto-detected, /22 or smaller, or `{subnets, [...]}`). The kernel
  has to ARP-resolve each address, and ARP can't be firewalled, so every live host lands
  in the ARP table, including ones that ignore ping. It then pings everything ARP knows.
  A MAC is live if its IP answers, or (Linux) the kernel marks the entry REACHABLE.
  Multicast/broadcast MACs and the host's own addresses are ignored.
- **Discovered devices.** An unknown identifier from a source listed in
  `{discover, [{sources, [lan, erl]}]}` gets a device created for it. It has no owner
  (`subject = undefined`), `origin = discovered`, and its id is the identifier itself
  (`{mac, <<"…">>}`). Network input never becomes an atom. Its `meta` holds the last
  IP, the reverse-DNS hostname if any, and `first_seen`. Capped at `max_devices`
  (default 500); hitting the cap alerts through `track_sensor`.
- **BLE is not in the default sources.** Phones rotate their BLE addresses every few
  minutes, so each rotation would be a "new device". T2 should discover only from
  ESPresense's stable ids, or with an allowlist. `bt` (the NUC's own scan) is, because
  `track_bt` only discovers public and static addresses, above an RSSI floor.
- **Claiming.** Listing a discovered identifier under a configured device moves it to
  that device on the next boot or `track_store:reseed()`, carrying the live evidence
  across so there is no "unknown" gap. The discovered device's old history stays under
  its old id.
- **Forgetting.** `track:forget(Id)` removes a discovered device (history kept). If the
  sweep still sees it, it comes back. Claim it or narrow `subnets` to stop that.
- **The tool** lists owned devices first, then "found on the network, no owner yet".
  It shows only the ones present now and counts the rest. A MAC with the
  locally-administered bit set is flagged as private (randomised), which almost always
  means a phone, tablet or laptop.
- **Migration.** Adding `origin` and `meta` to `track_device` is handled automatically:
  `track_store` migrates any table whose new fields were appended (only ever append),
  and still refuses to start on any other layout change.
- **Removed devices.** `track_store:presences/0` returns only devices that still exist.
  History of removed devices is kept but not reported as current.

- **Names** come from reverse mDNS first (`track_mdns`), then reverse DNS. `track_mdns`
  is plain Erlang. It sends RFC 6762 "legacy unicast" PTR queries
  (`20.1.168.192.in-addr.arpa`) from an ephemeral port to `224.0.0.251:5353`, so
  responders reply by unicast straight back, with no need to bind 5353 or join the
  group. Packets are built and parsed with binary matching (compression pointers
  followed with a jump limit; malformed packets yield nothing). The name follows the
  hostname only while it's still the automatic one, so a name set some other way
  later isn't overwritten. Hits are cached for an hour; misses are retried after 10
  minutes.

Seen on this network: 253 addresses swept, 7–8 hosts found, 5 with private MACs.
Reverse DNS named nothing (the router answers `nxdomain`). mDNS named the router
(`nbn.local`) and one Android device; the private-MAC phones don't answer. Possible
next step: an OUI vendor table for the non-private MACs.

## Ownership over Telegram (added after auto-discovery)

Devices belong to subjects, and subjects can now be places: `person | pet |
vehicle | place`. A car is a `vehicle`, the house a `place`. Both config and chat
can set this up. Chat is handled by `track_chat`, which `inky.erl` runs before the
LLM:

| Say | Does |
|---|---|
| `Athene is a person` (pet, vehicle/car, place/house) | adds an owner |
| `graviton belongs to Athene`, `... is owned by Athene`, `Athene owns ...` | assigns a device by name, hostname, MAC or IP |
| `7a:49:f6:07:fe:1b belongs to Athene` | a MAC never seen yet gets a device now |
| `nbn belongs to nobody` | clears the owner |
| `I am Wade` | links your Telegram user to an owner (`track_link`) |
| `graviton is mine`, `... belongs to me`, `I own graviton` | assigns to you |
| `graviton is a laptop` | sets the device's kind, from a fixed list (`?DEVICE_KINDS`) |
| `graviton is my laptop` | both |
| `who owns graviton?` | answers |
| `remove owner Athene` | chat-added owners only; their devices become unowned |
| `/owners` | lists owners and their devices |

Rules:
- **No LLM involved.** These messages write state, and qwen2.5:7b drops tool calls
  often enough to make writes through it unreliable.
- **No new owners from assignments.** An assignment never creates an owner, so a
  typo can't make a new person. Owners come only from "X is a ...".
- **Ordinary chat is left alone.** If neither side of "X belongs to Y" is a known
  device or owner, the message goes to the model unchanged. A name matching several
  devices is refused, with the candidates listed.
- **Storage:**
  - Chat subjects are `track_subject{origin = chat}`, with a lowercased binary id
    (never an atom).
  - Assignments are `track_owner{device, subject, by, at}`.
  - A reseed keeps both and re-applies the assignments after rewriting config
    devices, so **a chat assignment beats config**.
  - Each chat write ends with `mnesia:sync_log()`. Without it, a killed VM lost
    every edit made since Mnesia last dumped its log.
- **Who's home:** `where_is` with no name gives one line per owner, built by
  `track:subject_status/1` (pure):
  - Any device home means `home` if a device is fresh, `probably home` if all are
    stale. Otherwise a zone, then `away`, then `not seen for ...`.
  - Each line names the devices behind it. A phone left on the charger isn't its
    owner, and the reader should be able to tell.
  - Places only count devices online.
  - Unowned devices online are listed at the end.
- **Device kinds:** a kind set over chat lives in the same `track_owner`
  override as the owner. Both fields default to `keep` (never set), so a reseed
  re-applies only what chat actually changed. Removing an owner clears it from
  their overrides but keeps any kind.
- **Not done yet:** telling *who is asking* to `where_is` (it is still
  single-user). `track_chat` already gets the username, for "mine" and "I am".

