# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Inky is an Erlang/OTP application: a Telegram bot (via `telega`, Gleam) for one household,
running on a NUC. Messages go to fixed handlers first and otherwise to a local Ollama
model with tool calling. It tracks devices on the network, reads sensors, and drives the
TV, the Nest Hub and the Samsung washer/dryer. Each module's header comment is its
documentation; this file is the map, the rules and the cross-cutting gotchas.

Gleam has recently been introduced and any code that can be written in gleam should
be written in gleam.

Gleam lives in `gleam/` and is compiled to Erlang source by `scripts/gleam-gen.sh`
(rebar3's pre-compile hook): inky's modules into `src/gleam/`, each Hex package
(gleam_stdlib, telega and what it needs) into `src/gleam/deps/<package>/`. The output
is gitignored and not deployed: every build needs Gleam, the NUC included, which
generates its own from `gleam/` (fetching packages from Hex the first time). A Gleam
package that is really a rebar3 one (telega's `telemetry`) goes in `rebar.config`
instead.

## Commands

```bash
rebar3 compile          # build
rebar3 shell            # run the app (loads config/sys.config, starts inky)
rebar3 eunit            # all tests, modules in parallel; --module=M for one
```

No linter or CI.

**Tests run in parallel** (`test/inky_test_suite.erl`, `eunit_tests` in `rebar.config`):
every test module at once, each module's own tests in order. A test must not change what
tests running alongside see: no `application:set_env` on a key another module reads, no
`os:putenv`, no shared registered names, nothing written into inky's ebin. Give it its
settings with `inky_env:set_local/1` in a `{setup, local, ...}` fixture (the tests run in
the setup's process, the only one that sees them), or pass the value in
(`conversation_log:record/2`, `message_user:start_link(#{log_dir => D})`,
`inky_plugins:modules/1`, `inky_files:expand/2`). The suite's `?SERIAL` list (empty) is
the last resort.

**Claude may run `make deploy` and `make deploy-full`.** The user allowed this on
7 Nov 2026. Both run the tests first and finish with `make status`; report what status
says.

### Working interactively on the running bot

When iterating on code with the user, test changes on the NUC's running node by
hot-loading them, not by deploying each change:

1. Edit locally, then `make hot` (or `make hot FILES=src/x/y.erl`). Over Erlang
   distribution, no ssh, it sends the sources that differ from the node's `~/inky`,
   compiles and loads them there, and restarts only those modules' processes. A
   compile error loads nothing; fix it and run again. `make hot RESTART=no` loads
   without restarting, to keep a process's in-memory state (e.g. `ollama_worker`'s
   conversation).
2. Check the result in a remsh on the node: pipe expressions into
   `scripts/inky-remote.sh shell` (the same remsh as `make remote-console`, reading
   stdin; end of input ends only this side, the node keeps running). Never send
   `q().`, `halt()` or `init:stop()`: they run on the node and stop the bot. E.g.
   `printf 'inky_sensor_server:info(host_sensor).\n' | scripts/inky-remote.sh shell`.
   Bindings carry over between lines. The journal is
   `os:cmd("journalctl --user -u inky --since -5min")` from the same shell.
3. `make hot` runs no tests. Run `rebar3 eunit` locally alongside it.
4. Finish with `make deploy` once the change works, so the release on the NUC matches
   the source (hot-loaded beams are replaced by the next deploy anyway).

New modules are fine with `make hot`: a new sensor or track source is started under
its supervisor, a new tool or controller is offered from the next message, and the
module comes back after a restart. Use `make deploy` (or `make deploy-full`) directly
instead for `sys.config`, `vm.args`, dependencies, the systemd unit, a deleted module
(`make hot` leaves it loaded and running), or anything `make hot` reports it couldn't
do. If `make remote-check` fails, say so and fall back to `make deploy`.

How `make hot` works: `scripts/inky-remote.sh` (connection setup) runs
`scripts/inky_remote_client.erl`, which asks `reload:hashes/1` what differs and sends
it to `reload:hot/2`. That compiles with the release's own `compiler` (a load-only app
in `rebar.config`), writes the sources into `~/inky` only once all compiled, then calls
`reload:start_new/1` and `reload:restart/1` (through each supervisor, so restarts aren't
counted as crashes). The cookie fetch on first use is the only ssh.

### The NUC

`make deploy` from the Mac; `Makefile.md` covers every target. The release is built on
the NUC (it bundles ERTS and hackney's NIF) into `~/inky-release`; `~/inky` is the
source copy deploys rsync with `--delete`, so edits there are lost. The bot's systemd
user unit is tracked in `systemd/inky.service` and installed by every deploy: edit it
there. The NUC's Wi-Fi is a flaky USB MT7601U dongle; `systemd/net-watchdog.sh` (root,
`make install-netwatch`) reloads its driver when the router stops answering. Fedora's
workstation zone allows TCP/UDP 1025-65535 only, which is why distribution is pinned to
4370 and speech serves on 8099.

`config/vm.args` is the release's vm.args: `-sname inky` (the Mnesia directory is named
after the node, so don't rename it) and the fixed distribution port. Both deploys
install it with the NUC's random cookie put back.

**The todo queue** (`todo/process-todo.sh`, `src/todo/`): "todo: X" over chat adds a
line to `~/inky-work/todo.md`; "todo run" has `todo_runner` work through it with
`claude -p`, writing a proposed fix per item to `~/inky-work/todo-results/`. Details in
`todo.erl` and the script.

### Running as a release

```bash
rebar3 release                              # dev-mode release -> _build/default/rel/inky
_build/default/rel/inky/bin/inky console    # foreground, interactive shell
rebar3 as prod release                      # self-contained, bundled ERTS (what the NUC runs)
```

`telemetry` is a rebar3 dependency because telega (vendored Gleam, below) uses it;
`inky.app.src` declares it, `inets` and `ssl` so relx starts them before `inky`.

### Configuration

`config/sys.config` and `config/bot.config` are gitignored; copy the `.example` files.
`sys.config.example` documents every setting. Requires Erlang/OTP 27+, Gleam (on
the NUC too) and a local Ollama at `http://localhost:11434`.

## Layout

`src/` is split by role. rebar3 compiles subdirectories, and tools, controllers, sensors
and track sources are discovered by behaviour, so a module's folder is purely for people:

- `src/core/`: the bot (`inky`), `ollama_worker`, `inky_split`, app/supervisor,
  `message_user`, the shared APIs below, lifecycle/version, `validate`, `reload`,
  `conversation_log`.
- `src/tools/` (`inky_tool`, read-only), `src/controllers/` (`inky_controller`, things
  that act), `src/sensors/` (`inky_sensor`).
- Whole features keep their own sensor, tool and controller with them: `src/track/`,
  `src/memory/`, `src/samsung/`, `src/sony/`, `src/cast/`, `src/speech/`,
  `src/reminder/`, `src/igrill/`, `src/todo/`, `src/tuya/`, `src/car/`.
- `include/`: all `.hrl` files.

## Architecture

**Supervision tree** (`inky_sup`, one_for_one): children start in order and stop in
reverse, each after everything it calls: `message_user`, `ollama_worker`, `speech`,
`reminder_server`, `memory_store`, `todo_runner`, `morning`, `smartthings_auth`, `track_sup`, a
`telegram` group (rest_for_one: `inky`, then `telegram_poller`, the long poll, which
hands it updates), and last `inky_sensor_sup` (beam_sensor watches inky and would
otherwise alert "inky is not running" on every boot). Each subsystem supervisor has its
own restart budget, so a crash-looping sensor or source can't exhaust `inky_sup`'s
`{3, 5}`.

**Message flow**: `telegram_poller` hands updates to `inky` (cut down by `telegram.gleam`), which takes text messages and
button presses (`callback_query`, the TV remote) and skips everything else; a failure
handling one is logged, never a crash. `validate:for/1` checks `allowed_users`. Then
`inky:route/3` offers the text to `routes/0`, an ordered list of handlers
`fun(Text, #{chat, user, reply_to}) -> {reply, T} | {reply_pre, T} | pass`; the first
that answers wins, and `ollama_worker:ask/3` gets the rest. **Add a command by adding a
handler to `routes/0`.** Anything that writes state (reminders, memory, todos, device
ownership, saving a reply, "run X") is a route, not a tool: a small model says "done!"
without calling the tool.

**The model** (`ollama_worker`): `ask` is a cast, and the worker sends the answer
itself, so `inky` never waits. One shared conversation, the system prompt plus the
newest 40 messages; `/clear` empties it. Tools whose `matches/1` hits the message are
offered; calls run in up to 4 rounds, each under `inky_task:run/2`, with one status
message edited as they go. Exact tool results are sent as they are; after a single
such call the model's closing text is dropped (it retold the weather, so it arrived
twice). A compound question ("who's not home, and the weather
tomorrow?") is first split by `inky_split` into parts answered separately. Details in
`ollama_worker.erl`.

**Tools, controllers, sensors** (all discovered by `inky_plugins`):
- A tool (`inky_tool`) only looks. Its result is a binary (re-worded by the model if
  `interpret/0`), `{formatted, T}` (sent exactly) or `{preformatted, T}` (monospace).
- A controller (`inky_controller`) acts: `actions/0`, `needs_confirm/2`, `act/2`. When
  a yes is needed, `ollama_worker` holds the request until the next message. Every
  action is logged to `data/controllers.log`. Hardware control belongs here.
- A sensor (`inky_sensor`) polls on its own timer under `inky_sensor_server`, which
  caches the reading and runs `read/1` under a timeout; `sensor_tool` serves the cache,
  so the model never waits on hardware. `alerts/2` is edge-triggered: the user hears
  when a condition starts and stops, not while it holds. This is how the bot speaks
  first.

**Shared APIs** (use these rather than re-rolling them):
- `inky_telegram`: `send/2`, `send_pre/2` (monospace, split under Telegram's cap),
  `owner/0`, `bot/0`. Never raises. Sending goes through the Gleam `telegram` module
  (telega's typed API over httpc, `telegram_ffi.erl` for the HTTP), as does
  receiving. Unprompted messages go via
  `message_user:send/2` (async, ordered, logged with a label).
- `inky_env:get([section, key, ...], Default)`: settings through nested
  proplists/maps, read fresh each call; `undefined` counts as unset.
  `inky_env:set_local/1` lays settings over it for the calling process (tests). Read
  settings through `inky_env`, not `application:get_env`, so tests can do that.
- `inky_http`: `request/5` (`{ok, Status, Body}` or `{error, _}`, never raises),
  `get_json/2`, `truncate/1`. Callers decide what a status means.
- `inky_task:run(Fun, TimeoutMs)`: run in a monitored process, `{ok, V}` or
  `{error, timeout | {crashed, _}}`, nothing left in the mailbox.
- `ollama`: `json(Messages, Schema, Opts)` for structured replies, `stream/2` for chat.
- `inky_tool:mentions/2` for `matches/1`, `inky_tool:function/4` for `schema/0`.
- `inky_files:resolve(Path, read | write | execute)`: every file tool's path check
  (per-kind roots from the `files` setting, `..` and symlinks resolved, secrets always
  refused).
- `inky_plugins:implementing(Behaviour)`: discovery by the beams in inky's `ebin`
  (not `inky.app`, so `make hot`'s new modules count); `inky_app:start/2` loads them
  all first, since embedded mode loads nothing on demand.
- `inky_fmt`: byte/duration/percentage wording, so sensors read alike.
- `conversation_log:record/1`: every question and answer, and every message the bot
  starts, one Markdown file each under `~/conversations` (outside anything a deploy
  touches). Never fails the caller.

**Start/stop notices** (`inky_lifecycle`): a start message once `inky_sup` is up, and
"shutting down" from `inky_app:prep_stop/1` (the last moment message_user works).
`data/lifecycle.term` tells a clean stop from a crash at the next start. Both carry the
version `make deploy` writes to `priv/version`.

**Long poll** (`telegram_poller`): one `getUpdates` at a time, which Telegram answers
within 50s and httpc gives up on 30s after that, so a poll can't hang; failures back
off up to a minute and never stop it. It replaced pe4kin, whose poll hung on a
connection that died silently (Oct 2026: the bot was deaf for four days, hence the
watchdog it needed) and whose start stopped the node when Telegram was slow to connect.

**Device tracking** (`src/track/`, design in `tracking-plan.md`): where each device is
(home/away/zone/unknown, plus room), not where people are. Sources (`track_lan` ARP
sweeps with mDNS names, `track_bt` Bluetooth scans, `track_erl` messages) feed
`track_engine`, which keeps evidence in ETS, runs the pure `track_infer`, and publishes
changes to the `pg` group `track_events`. Unknown identifiers become discovered devices.
`track_store` holds everything in Mnesia, which it starts itself. Chat ownership and
naming is `track_chat`, the inventory `device_tool` (`/devices`), "who's home"
`track_tool`, phones leaving and returning `track_away`, new devices on the network
`track_new`. Rules:
- Never make an atom from network input: discovered device ids are their identifier.
  Print ids with `track:label/1`.
- `track.hrl` records are Mnesia tables and may only grow by appending fields (migrated
  automatically; anything else stops startup). Chat writes call `mnesia:sync_log()`.
- Telegram Desktop wraps code blocks wider than ~50 characters, so every
  `{preformatted, _}` table stays within 50.

**Features**, each documented in its module:
- Weather (`weather_tool`): Open-Meteo, places geocoded nearest the home `city`.
- Reminders (`reminder`, `reminder_time`, `reminder_server`): a route, with
  phrasings normalised to "remind me ..."; DETS, sent late after downtime.
- Sony TV (`bravia`, `bravia_command` for `/tv`, `bravia_remote` buttons, `bravia_sensor`).
- Nest Hub (`cast`, a Cast v2 client; `cast_command` for `/hub`; `cast_sensor`).
- Speech (`speech`): local TTS served over HTTP and played on the Hub, `announce/2` for
  reminders, alerts and presence.
- iGrill (`igrill` over BlueZ D-Bus, `igrill_sensor`, `/grill`).
- Car (`elm327` over a raw RFCOMM socket, `obd` decoding, `car` sessions,
  `car_sensor` scheduling and alerts, `car_command` for `/car`): an ELM327 Bluetooth
  OBD-II dongle in the RAV4. Parked: the 12V battery only; running: data and fault codes.
- Smart plugs (`tuya_plug` over `tuya`, the Tuya local protocol 3.3-3.5, and
  `tuya_command` for `/plug` and "turn off the <name>", all Gleam; `tuya_sensor` and
  `tuya_controller` are Erlang, as plugins must declare a behaviour). Named by
  their `/devices` name (found by MAC). Each needs its id and local key from Tuya's
  cloud (`sys.config.example`).
- Samsung washer/dryer (`smartthings`, `smartthings_auth` for the rotating OAuth
  token, `samsung_sensor`, `samsung_controller`): cloud only.
- Morning brief (`morning`, a Gleam actor registered as `morning`; wording and timing
  rules in `morning_brief`; `morning_ffi.erl` for inky's side): weather, today's
  reminders and what inky sent since your last message, once a day with your first
  message (or Nest Hub use, `hub_activity` from `cast_sensor`) from 05:00 or at 11:00,
  whichever comes first; "good morning" or `/morning`
  any time. "Away" uses `message_user:recent/1`, kept in memory only.
- Memory (`memory` route, `memory_store`, `memory_tool`): "remember that X" keeps X
  exactly, in DETS; "memories", "what do you remember about X", "forget memory 3"; the
  model searches it with `recall_memory`. Nothing is inferred from conversation: the
  rule-based fact extractor it replaced stored greetings and questions (Nov 2026).
- File tools (`read_file_tool`, `write_file_tool`, `execute_tool`) and `save_reply`
  ("save this to learning.md", the last reply written exactly).
- Host and VM health (`host_sensor`, `beam_sensor`: watch `inky`'s mailbox depth).

## Erlang style

- **Never use the `catch Expr` expression.** It is deprecated (`warn_deprecated_catch`
  in `rebar.config`) and swallows every class of error alike. Use `try ... catch ... end`,
  catching only what is expected: `try port_close(Port) catch error:badarg -> ok end`.
  A bare `catch` keyword inside `try` is fine; the standalone expression is not.

## Known rough edges worth flagging if touched

- Logging is `io:format` throughout (journald captures stdout). Moving to `logger`
  would give levels and metadata, but changes every log line people grep for.
