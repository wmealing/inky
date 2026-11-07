# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Inky is an Erlang/OTP application: a Telegram bot (via `pe4kin`) that forwards user
messages to a local Ollama instance for LLM-driven responses, with a tool-calling
mechanism for dispatching LLM tool requests to local Erlang functions. It's an early-stage
project (single-user validation, mock tools) intended to grow into home automation /
hardware control / server monitoring.

## Commands

```bash
rebar3 compile          # build
rebar3 shell            # run the app (loads config/sys.config, starts gun/pe4kin/inky)
rebar3 eunit            # tests (test/: tracking inference, validation, ARP parsing)
```

`rebar3 eunit` runs `test/inky_test_suite.erl` (`eunit_tests` in `rebar.config`): every
test module in parallel, each module's own tests in order. So a test must not change
what tests running alongside see: no `application:set_env` on a key another module
reads, no `os:putenv`, no shared registered names, nothing written into inky's ebin.
Give it its settings with `inky_env:set_local/1` in a `{setup, local, ...}` fixture
(the tests run in the setup's process, and only that process sees them), or pass the
value in (`conversation_log:record/2`, `message_user:start_link(#{log_dir => D})`,
`inky_plugins:modules/1`, `inky_files:expand/2`). The suite's `?SERIAL` list (empty)
is the last resort. `rebar3 eunit --module=M` runs just M.

There is no linter or CI configured yet.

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

Deploying to the NUC: `make deploy` from the Mac. See `Makefile.md`. The NUC's Wi-Fi
is a flaky USB MT7601U dongle; `systemd/net-watchdog.sh` (a root system service,
`make install-netwatch`) reloads its driver when the router stops answering ping. The bot's
systemd user unit is tracked in `systemd/inky.service` and installed by every deploy,
so edit it there rather than on the NUC.

### The todo queue (`todo/`)

`todo/process-todo.sh` works through `~/inky-work/todo.md` on the NUC with Claude Code
(`claude -p`), one line at a time, filling `todo/prompt-todo.txt` (beside it). Deploy
puts both in `~/inky/todo/`, and both deploys link `~/bin/process-todo.sh` to it
(`INSTALL_TODO` in the Makefile; a plain file there is replaced). Claude runs in `~/inky-work`, reads `~/inky`, the journal and
`~/conversations`, and writes `~/inky-work/todo-results/<timestamp>.md` (a proposed fix
as a diff: `~/inky` is the rsync'd deploy copy, so edits there would be lost), or
`todo-item-<timestamp>.md` when blocked; each run's output goes to `todo-log/`. An item
leaves the queue only once its run succeeds; a failure stops the queue. Over chat
(`todo`, in `inky:routes/0`): "todo: <text>" / `/todo <text>` appends a `- [ ]` line,
`/todo` / "todos" lists what's waiting (numbered), "todo 2" shows one, "todo edit 2 <text>" /
"change todo 2 to <text>" rewrites one and "todo delete 2" / `/todo rm 2` drops it (refused
while a run is going: the script drops the top line when done, so it would drop the wrong one), and "todo run" / `/todo run` has `todo_runner`
(under `inky_sup`) start `~/bin/process-todo.sh` as a port, one run at a time, killed past
`timeout_min` (120). When it exits, one message ("todo" in the conversation log) gives
each item with its result's Status line, or "blocked" if it wrote `todo-item-<ts>.md`. Permissions are
fixed flags (no approvals unattended): edits only in `~/inky-work`, the real
`~/inky/config/sys.config`/`bot.config` refused, and no general shell file commands.

### Running as a release

`rebar.config` defines a `relx` release (`inky`) plus a `prod` profile that bundles ERTS.

```bash
rebar3 release                              # dev-mode release -> _build/default/rel/inky
_build/default/rel/inky/bin/inky console    # foreground, interactive shell
_build/default/rel/inky/bin/inky start      # daemonized
_build/default/rel/inky/bin/inky stop

rebar3 as prod release                      # self-contained release with bundled ERTS
rebar3 as prod tar                          # ship as inky-<vsn>.tar.gz
```

`config/vm.args` is the release's vm.args (`-sname inky`: the Mnesia directory is named
after the node, so don't rename it). It pins the distribution port to 4370 so
`scripts/inky-remote.sh` (`make remote-check`, `make remote-console`, `shell`) can connect from
another machine without epmd. Both deploys install it with the NUC's random cookie
put back.

`make hot` (`scripts/inky-remote.sh hot`, `scripts/inky_remote_client.erl`) is the
quick test loop on the NUC, entirely over distribution: `reload:hashes/1` says which
sources differ from the node's `~/inky`, and `reload:hot/2` takes them as binaries,
compiles them (with the NUC's asdf OTP compiler, found by the node, since the
release has none), loads them, writes them into `~/inky` only once all compiled,
then restarts only those modules' processes (`reload:restart/1`, through their
supervisors so it isn't counted as crashes) and starts new sensors/track sources
(`reload:start_new/1`). The cookie fetch on first use is the only ssh. Use it while
testing; config or deps still need `make deploy`.

`inky.app.src` must declare `gun` and `pe4kin` in `applications` (not just `hackney`) —
without that, relx has no dependency info to order application startup and will start
`inky` before `gun`'s supervisor exists, crashing on boot.

### Configuration

Two config files are required and are gitignored-by-convention (`.example` versions are
tracked instead):

```bash
cp config/sys.config.example config/sys.config   # bot name/token, home city
cp config/bot.config.example config/bot.config
```

`config/sys.config` sets the `inky` app env (`name`, `token`) and the `weather` app env
(`city`, the weather tool's "home"; default Brisbane).

Requires Erlang/OTP 27+, Rebar3, and a local Ollama instance serving `llama3.2` (or
another model) at `http://localhost:11434`.

## Layout

`src/` is split by role. rebar3 compiles subdirectories, and tools, sensors, controllers
and track sources are discovered from the app's module list, so a module's folder is
purely for people:

- `src/core/`: the bot, `ollama_worker`, `inky_split`, app/supervisor, `message_user`,
  the shared APIs (`inky_telegram`, `inky_env`, `inky_task`, `ollama`, `inky_plugins`),
  `inky_files`, `inky_fmt`, lifecycle/version, `validate`, `reload`.
- `src/sensors/`: the `inky_sensor` behaviour, its server/supervisor, `host_sensor`,
  `beam_sensor`.
- `src/tools/`: read-only things the model can call (`inky_tool`): `inky_tools`,
  `read_file_tool`, `weather_tool`, `sensor_tool`.
- `src/controllers/`: things that change the world (`inky_controller`):
  `inky_controllers`, `execute_tool`, `write_file_tool`.
- `src/track/`, `src/fact/`, `src/samsung/`, `src/sony/`, `src/cast/`, `src/speech/`,
  `src/reminder/`, `src/igrill/`: whole features. Each keeps its own
  sensor and tool/controller (`track_sensor`, `fact_tool`, `samsung_sensor`,
  `samsung_controller`, ...) with it rather than in the folders above.
- `include/`: all `.hrl` files.

## Architecture

**Supervision tree** (`inky_sup`, one_for_one): children start in order and stop in
reverse, each after everything it calls: `message_user`, `ollama_worker`,
`smartthings_auth`, `fact_sup`, `track_sup`, a `telegram` group (rest_for_one:
`pe4kin_receiver`, the long poll, then `inky`, subscribed to it), and last
`inky_sensor_sup`: beam_sensor watches inky and would otherwise alert "inky is not
running" on every boot. Each subsystem supervisor has its own restart budget, so a
crash-looping sensor or source can't exhaust the top one. If the receiver dies,
inky restarts after it and subscribes and polls afresh; if only inky dies, the receiver
is left alone. `pe4kin:launch_bot/3` is called with `receiver => false` in
`inky_app:start/2`, only to register the token: with a receiver it would start one
linked to the caller and unsupervised.

`inky:init/1` subscribes (`self()`, never the module name: pe4kin monitors a pid, and
an unregistered name is an instant `noproc`) and starts polling. Starting polling
always stops any existing poll first (pe4kin refuses a start while it thinks it is
polling) and resumes after the last update id.

**Start/stop notices** (`inky_lifecycle`): `inky_app:start/2` sends a start message
once `inky_sup` is up. `inky_app:prep_stop/1` sends "shutting down" with
`message_user:send_sync/2` (5s cap) before the tree is torn down, the last point
where pe4kin still works. That covers anything going through `init:stop/0`: systemd,
`bin/inky stop`, SIGTERM. A killed or crashed VM can't send one, so
`data/lifecycle.term` holds `{running, T}` or `{stopped, T}`. The next start says
"back up, down for N" or "started after an UNEXPECTED stop". Both messages end with
the version from `inky_version`: `make deploy` writes `priv/version` (deploy time,
git commit, ", modified" if uncommitted), read once at start into a persistent_term.
`inky.erl` answers `/version` with it directly; `make version` asks the running node.

**Message flow**: pe4kin delivers `{pe4kin_update, _, Update}` to `inky`.
`inky:text_message/1` takes plain text messages, `inky:callback_query/1` button presses
(the TV remote), and everything else (edits, photos, `my_chat_member`) is skipped; a failure handling one is logged, never a crash, because
the updates behind it are already in inky's mailbox. `validate:for/1` checks the
username against the `allowed_users` setting. Then `inky:route/3` offers the message
to an ordered list of handlers (`routes/0`: fixed commands, reminders, the device list,
`/tv`, `/hub`, `track_chat`, "run X"), each `fun(Text, #{chat, user}) -> {reply, T} | {reply_pre, T} | pass`; the first that answers
wins, and `ollama_worker:ask/2` gets the rest. **Add a command by adding a handler to
`routes/0`.**

`ollama_worker:ask/2` is a cast: the answer goes to Telegram from the worker, so inky
never waits on the model and keeps watching its connection. One shared conversation,
capped at the system prompt plus the newest 40 messages (past the context window
Ollama drops the oldest, the system prompt first). `/clear` (`/new`, `/reset`, "start
over", `inky:is_clear_command/1`) empties it back to the system prompt with
`ollama_worker:clear/0`; facts, reminders and devices are separate stores and stay. Each tool call runs under
`inky_task:run/2` (60s), so a crashing or hanging tool is a failed result, not a dead
worker; anything else that fails while answering is apologised for and the history
kept as it was.

**Shared APIs** (use these rather than re-rolling them):
- `inky_telegram`: `send/2`, `send_pre/2` (monospace, split under Telegram's cap),
  `owner/0` (`owner_chat_id` setting), `bot/0`. Never raises. A send that fails on the
  connection (`{error, http, _}`, or pe4kin crashing) rebuilds pe4kin's send pool
  (`pe4kin_http:stop_pool/0`, `start_pool/0`, serialised by `global:trans`) and retries
  once: the pool's HTTP/2 connection has no keepalive and dies after ~20 min idle, and
  until Nov 2026 every send then failed until a restart. Unprompted messages go
  via `message_user:send/1` (async, ordered).
- `inky_env:get([section, key, ...], Default)`: settings through nested
  proplists/maps, read fresh each call; `undefined` counts as unset.
  `inky_env:set_local(#{Key => Value})` lays settings over it for the calling
  process only (tests). Read settings through `inky_env`, not
  `application:get_env`, so tests can do that.
- `inky_task:run(Fun, TimeoutMs)`: run in a monitored process, `{ok, V}` or
  `{error, timeout | {crashed, _}}`, nothing left in the mailbox.
- `ollama`: `json(Messages, Schema, Opts)` for structured replies, `stream/2` for
  chat; `url/0`, `model/0` from the `ollama` setting.
- `inky_tool:mentions(Content, Words)` for `matches/1`, and
  `inky_tool:function(Name, Description, #{arg => {Type, Desc}}, Required)` for
  `schema/0`.
- `inky_plugins:implementing(Behaviour)`: how tools, controllers, sensors and track
  sources are discovered. It goes by the beams in inky's `ebin`, not `inky.app`'s
  module list, and loads any not yet loaded (embedded mode loads nothing on demand),
  so modules `make hot` added are found. `inky_app:start/2` calls
  `inky_plugins:modules/0` first, so they also survive a restart.

**Ollama tool-calling loop** (`ollama_worker:process_interaction/3`): posts the
history plus the schemas of tools whose `matches/1` hits the message to `/api/chat`.
The tools the model calls are dispatched and their exact results sent (see *Tool
results*); then `rounds/5` shows the model every result and lets it call another tool or
answer, up to `?MAX_ROUNDS` (4) rounds, the last offered no tools. A call already made
(same name and arguments) is never run again; only repeats ends the loop. Later rounds
stream *quietly* (`send(quiet, _)`), so a reply of just `DONE` (told to say so when the
exact results already answer) sends nothing, and after a single call whose exact result
was sent the closing text is dropped whatever it says (`adds_to/2`): qwen2.5 retold the
weather instead of saying DONE, so it arrived twice. It is kept after several calls (it
ties them together) and when a reading must be put into words. Readings to interpret that the model never
relays go out raw. One status message is sent at the first tool round and edited after
each (`inky_telegram:send_status/2`, `edit_text/3`): "🔧 Working: step 2 of up to 4",
then "✅ Done in 2 steps" / stopped at the limit / waiting for a yes, listing each step's
calls; `typing/1` shows while the model thinks.

**Compound questions** (`inky_split`): a small model handed "who's not home, and
what's the weather tomorrow?" answers one half and drops the other. So a message that
looks compound (a joining word, two question marks, a comma before a question word) is
first split by a short JSON-output request into standalone questions, with references
resolved ("will it rain there" becomes "will it rain in Greenbank"). `ollama_worker`
then answers each part through the normal path, each with its own matched tools, and
history records the original message with all the answers. Any doubt (a bad reply, one
part, more than 5, a reply far longer than the message) leaves the message whole.
Tool keyword matching is per part, so a tool's `matches/1` must catch the phrasings
people use ("who is not home", "home ?"); a missed match means the tool isn't offered.

**Weather** (`weather_tool`): Open-Meteo, no API key. Current conditions plus a 7-day
forecast; `day` is today/tomorrow/a weekday/a date/week, counted from the *place's*
own today. Places are geocoded preferring an exact name in the home country (nearest
the `weather` app env `city`), then an exact name anywhere, then a local prefix match.

**Controllers** (`inky_controller` / `inky_controllers`): tools only look; anything
that acts is a controller instead. It declares `actions/0` (each with a JSON-schema
`parameters`) plus `matches/1`, `needs_confirm/2`, `act/2` and optionally `describe/2`.
`inky_controllers` offers each action to the model as a function, named after the
controller when it has one action (`execute_file`, `write_file`, unchanged from when
they were tools) and `Name_Action` otherwise. `inky_tools:relevant_schemas/1` and
`dispatch/2` fall through to it, so `ollama_worker` sees controllers as tools. When
`needs_confirm/2` is true, `request/2` returns `{confirm, Prompt, Request}`;
`ollama_worker` sends the prompt and keeps the request in `#state.pending` until the
next message, which carries it out (`perform/1`) if it's a yes and drops it otherwise.
`execute_file` confirms commands on `execute_tool`'s `?NEEDS_YES` list and anything with
shell syntax; `write_file` confirms overwriting an existing file. Every action carried
out is logged, one line each, to `data/controllers.log` (`controller_log` app env).
Hardware control (lights, the Samsung appliances below) belongs here.

**Reminders** (`src/reminder/`): "remind me to X tomorrow at 7pm" / "remind me in 20
minutes to X", "reminders", "cancel reminder 3" / "cancel the oven reminder". Handled
by `reminder:handle/2` in `inky:routes/0`, before the model: they write state, and a
small model would say "sure!" and do nothing. Other phrasings ("set a reminder for me to
X in 1 minute", "can you remind me", "reminder: X", "tell me in 10 minutes to X", "wake
me up at 7am") are rewritten to "remind me ..." by `reminder:normalize/1` first: on 1 Nov
2026 "set a reminder..." reached the model, which said it had set one. The system prompt
also says the model can't set reminders and must point to "remind me". A "remind me" whose time can't be read
gets a "when?" reply, never the model. `reminder_time:parse/2` reads times *forwards*
("at 7pm" is the next 7pm; a day alone is 9am; "today at 7am" after 7am is an error, not
tomorrow); `fact_time` reads them for past events and is not reused. `reminder_server`
(a permanent child of `inky_sup`) keeps them in DETS (`data/reminders.dets`), sets one
timer for the soonest, deletes a reminder only once Telegram has it (a failed send
retries a minute later), and sends anything that fell due while inky was down at
start, marked late. Reminders are per chat.

**Sony BRAVIA TV** (`src/sony/`): `bravia` is a thin client for the TV's REST API
(JSON-RPC over `POST http://<tv>/sony/<service>`, error replies are HTTP 200 with
`"error": [Code, Text]`). Each method has an auth level: `none` (power, volume,
connected inputs), `private` (what's playing), `generic` (every control); the last two
need the pre-shared key from the TV's IP-control settings, sent as `X-Auth-PSK`.
`bravia_sensor` ("tv") works in stages: unconfigured says so, keyless gives power/volume/
inputs plus a note, keyed adds what's playing (an app in front comes back as error 7
"Illegal State", reported as "in an app"). Settings: `{bravia, [{host, ...} | {mac, ...},
{psk, ...}]}`; `mac` finds the IP through the tracker. Screen mirroring is left out of
"connected inputs" (built in, always connected).

`/tv` (`bravia_command`, in `inky:routes/0`) controls it: on/off, volume (absolute or
"up"/"down", sent as a string, "+5" style), mute, inputs and input switching, apps,
and remote keys (`/tv play`, `pause`, `stop`, `back`, `ok`, `down 3`, `/tv key <name>`
for any key in `/tv keys`). A key press is IRCC, not JSON-RPC: the codes come from
`getRemoteControllerInfo` (no key needed) and each press is a SOAP POST to
`/sony/IRCC` with the PSK; key names match exactly, never partially.
`/tv remote` (`bravia_remote`) sends all of it as inline buttons under one message: a
press is a `callback_query` update, which `inky` checks with `validate:for/1` and hands
to `bravia_remote:callback/2`; the result shows as Telegram's brief notice (over 200
characters goes to the chat), and the inputs/apps/more-keys pages swap the buttons on
the same message. Buttons act through `bravia_command:run/1`, so wording matches `/tv`.
Text goes to the TV's open text box with `appControl.setTextForm` v1.0 (error 7 means
no box is open): `/tv type <text>` keeps the text's case, and the remote's ⌨️ Type
button sends `bravia_remote:prompt/0` as a force_reply. A message replying to it
(`reply_to` in the route Ctx) is typed by `bravia_remote:reply/2`, first in
`routes/0`, and kept from the fact extractor. No state is held between the two.
Typed commands act at once, no confirmation. `/tv` alone shows the status, a setup
checklist (address, key) with the steps for whatever is missing, and the commands.
With no address set, `bravia:find/0` asks every device the tracker sees online
whether it is a BRAVIA and offers the exact `{mac, ...}` line; it never sends the key
to them (`call_at/6` takes the key explicitly; only the configured TV gets it). Waking
from standby also needs Remote start on (Settings > Network).

**Google Cast / Nest Hub** (`src/cast/`): `cast` is a from-scratch Cast v2 client: TLS
to port 8009 (self-signed, unverified), 4-byte-length-prefixed protobuf `CastMessage`s
(`encode/1`/`decode/1`, pure) carrying JSON. No account or pairing. Each call connects,
CONNECTs to `receiver-0`, makes one request, waits for the reply with its `requestId`
(answering PINGs), and closes; media keeps playing after. `status/1` (volume, the app in
front; Backdrop = the idle photo frame), `media/1`, `set_volume/2`, `set_mute/2`, `stop/1`,
`stop_session/2` (only if still in front), `load/4` (Default Media Receiver plays a URL),
`info/1` (HTTP :8008 eureka_info: name, firmware), `find/0`. `cast_sensor` ("display") and
`/hub` (`cast_command`) sit on it; settings `{google_cast, [{mac | host, ...}]}`.
Assistant features (questions, routines, broadcasts, timers, Google Home devices) are
cloud-only and not reachable.

**Speech** (`src/speech/speech.erl`, a gen_server under `inky_sup`): text to WAV with a local
engine (piper if `piper_model`, else espeak-ng, flite, macOS say), the text always via a
file, never a command line (piper's stdin goes through `sh -c` with positional params).
Clips live in `data/speech` (hash-named, cached, newest 50 kept) and are served by an
inets httpd on `port` (8099; Fedora's workstation zone allows 1025-65535) whose
document_root is that folder only. `say/1` loads the clip on the Hub and, after its WAV
length, stops that session so the Hub goes back to its photo frame. Every clip starts
with `lead_in_ms` (1500) of silence (`pad_wav/2`): the Hub swallows the first second or
two while the receiver launches, so "all your base are belong to us" was "long to us".
`speed` (0.85) slows every engine alike: words per minute for espeak-ng and say,
a duration stretch (`--length_scale`, `duration_stretch`) for piper and flite.
On the NUC piper is the upstream release build in `~/.local/opt/piper`, linked from
`~/.local/bin/piper`, with voices in `~/.local/share/piper`; engines are looked for
in `~/.local/bin` as well as PATH, because the user unit's PATH is only
`/usr/local/bin:/usr/bin`. `announce(Kind, Text)`
is called by reminder_server (`reminder`), sensor alerts (`alert`) and track_away
(`presence`); it speaks only if Kind is in `announce` (default reminder, alert), outside
`quiet_hours` (22-7), and not over another app unless `interrupt`. It never fails the
caller: the Telegram message is the record. inets is in inky.app.src, so the release
needs `make deploy-full` once.

**iGrill thermometer** (`src/igrill/`): `igrill` talks GATT through BlueZ over D-Bus
with `busctl` (a port, no shell, one call per step). `GetManagedObjects --json` fails on
busctl 259 ("Failed to dump DBus message to JSON"), so characteristics are found with
`busctl tree --list` and asked their UUID each. Each connection must be authenticated: an
all-zero 16-byte app challenge, then the device's challenge written back unchanged (no AES
key). Temperatures are 2 bytes LE in the device's unit (`06ef0001`: 0 = °F), 63536 =
unplugged / no target; a threshold is 4 bytes (low alarm, always 63536, then the target).
Connects only when track_bt's last scan heard it (a trusted iGrill that's off would
otherwise cost a 20s Connect per poll), marks it Trusted so BlueZ keeps it, and holds the
connection, so the Weber app can't connect meanwhile. `igrill_sensor` ("grill") treats off
or out of range as a reading; alerts for target reached (held until unplugged or
retargeted), a probe unplugged or the iGrill lost short of its target, and low battery.
Targets are the device's own thresholds: `/grill 63` (`igrill_command`) writes one, on
the sensor's connection only. Settings: `{igrill, [{mac, ...}]}`.

`track:address(Section)` (host, or the tracker's IP for `mac`) and
`track:probe_online(Fun, Ms)` (ask every device at home, in parallel) are shared by the
TV and the Hub.

**Samsung appliances (SmartThings)** (`src/samsung/`): the washer/dryer, read as a
sensor and driven as a controller, all through the SmartThings cloud REST API.

- `smartthings` is the thin REST client (`devices/0`, `status/1`, `command/4`). It
  only spends a token and parses JSON; the `parse_*` functions are pure and
  unit-tested against the API's shapes. On a 401 it asks `smartthings_auth` for a
  fresh token and retries once.
- `smartthings_auth` is a gen_server (a permanent child of `inky_sup`) that owns the
  access token in one of two modes, chosen from the `smartthings` app env:
  **OAuth** (`client_id`/`client_secret`/`refresh_token`) or a **personal token**
  (`token`, which SmartThings expires in 24h). In OAuth mode it refreshes when the
  token nears expiry or after a 401. SmartThings **rotates the refresh token on every
  refresh** and invalidates the old one, so refreshing is serialised through this one
  gen_server (a race would strand us) and the rotated token is persisted to
  `data/smartthings.oauth` (outside the rsync'd tree, kept across deploys) and read
  back in preference to the bootstrap `refresh_token` in config. The one-time OAuth
  bootstrap is written up in `config/sys.config.example`. With no credentials the
  mode is `none` and the sensor just reports "not set up".
- `samsung_sensor` (`appliances`) lists the laundry devices (re-listed every 10 min),
  polls each one's status on the sensor timer, and renders a line like
  "Dryer (dryer): running, drying, done about 21:26 (15m left), remote control off".
  Its `alerts/2` is edge-triggered on `run → stop`, so the bot says "Dryer has
  finished." on its own; `resolved({finished,_})` is `silent`, so no "all clear"
  follows.
- `samsung_controller` (`appliance`) starts/pauses/stops a machine. Starting or
  stopping waits for a yes (`needs_confirm`); pausing doesn't. A remote start is
  refused locally when the machine's remote control is off, because Samsung rejects
  it anyway — the "Smart Control" button has to be pressed at the machine first.
- `samsung_coap` is a from-scratch CoAP/DTLS (RFC 7252 + 7959 block-wise) client for
  the **local** OCF protocol the appliance also speaks on UDP 5684, using the
  `erl_cbor` dep to decode payloads. It is **not wired into the sensor/controller**:
  the transport and discovery resources (`/oic/res`, `/oic/d`, `/oic/sec/doxm`) are
  reachable without a certificate, but reading actual state (`/operational/state`)
  returns 4.01 Unauthorized — the device's `sct` credential bitmask is certificate-
  only, and obtaining that cert needs Samsung's undocumented provisioning. It is kept
  for diagnosis (`samsung_coap:diagnose/1`) and as the basis for a future local path
  if the certificate problem is ever solved; the cloud is the working route today.

**Conversation log** (`conversation_log`): every text query and the final answer sent
for it, one Markdown file each, `<dir>/<date>/<HH-MM-SS.mmm>.md`, `dir` from the
`conversations` app env, default `~/conversations` (on the NUC `/home/bot/conversations`,
outside the release and the rsync'd source, so no deploy touches it). Each also says what answered (the route's name from
`inky:routes/0`, or "model (<name>)"), how long it took, the tool steps, and inky_split's
parts. `inky:route/3` records the fixed handlers; `ollama_worker` records model answers
once complete (`answer_message/3` returns the log entry with the state). Messages the bot
starts are logged too, with no question ("started by: inky (reminder)", text under
"## Message"): `reminder_server` once Telegram has a reminder, and `message_user` for the
rest, each caller giving a label (`send/2`, `send_sync/3`: "alert (<sensor>)",
"presence", "lifecycle"). Never fails the caller.

**Saving a reply** (`save_reply`, in `inky:routes/0`): "save this (plan) to
learning.md", "write your last answer to plan.txt", "overwrite X with that" write
`ollama_worker:last_reply/0` exactly, through the `write_file` controller (roots,
secrets, log). An existing file is replaced only with "overwrite"/"replace". Why: a 7B
model copying a long reply into a tool argument truncates it, and on 1 Nov 2026 it wasn't
offered `write_file` at all (its `matches/1` needed the word "file"; a filename now
counts), read the file instead, and claimed to have saved it.

**Tool results**: a plain binary from `dispatch/1` is re-worded by the model if the
tool's `interpret/0` is true, else sent as-is. A tool can override that per result:
`{formatted, Text}` is sent exactly as written, `{preformatted, Text}` in a monospace
`<pre>` block (HTML-escaped, split between lines under Telegram's 4096 cap) so tables
line up. `where_is` returns `{formatted, _}`, `execute_file` `{preformatted, _}`.

**File tools** (`read_file`, `write_file`, `execute_file`): every path goes through
`inky_files:resolve/2`. It checks against per-kind roots from the `files` app env
(defaults: read `~/inky` then `~/inky-work`, write `~/inky-work` then `~/inky`, so a
new file survives deploys; execute `~/inky-work`; a relative path is taken from the first
root that has it, else the first), resolves
`..` and symlinks, and always refuses secrets (`sys.config`, `bot.config*`,
`vm.args`, `.erlang.cookie`, `.ssh`). `read_file` also lists directories and expands
globs (12 KB of content per call, saying what it left out). With `show: true` it
returns `{preformatted, _}`; otherwise the model answers from it, using the tool's
own `interpret_instruction/0` (an optional `inky_tool` callback). `execute_file` also
takes a bare command name ("date", "df -h"): a same-named executable in the first
execute root wins, else `os:find_executable/1` on PATH. It runs without a shell, in
the first execute root, and refuses arguments naming secrets (`sh -c` gets round
that, so PATH lookup effectively allows any command to the allowlisted user). A chat
message starting "run"/"execute"/"launch" whose command is recognisable is run by
`execute_tool:chat/1` from `inky.erl`, before the model: qwen would otherwise
sometimes skip the tool and invent the output from earlier replies. The opposite
miss, the model writing a ```` ```bash ```` block instead of calling the tool (it
isn't offered unless `matches/1` hits), is caught in `ollama_worker:after_answer/4`
on the plain-answer path only, and handed to the `execute_file` controller
(`execute_tool:script_args/1`). One simple command runs at once. Anything on
`?NEEDS_YES`, shell syntax, or several lines waits for a yes, then runs under `sh -c`. On the NUC,
`~/inky` is the copy `make deploy` rsyncs with `--delete`, so edits the bot makes
there are overwritten by the next deploy.

**Sensors** (`inky_sensor` / `inky_sensor_server` / `inky_sensor_sup`): background
pollers, deliberately *not* `inky_tool` modules. Tool dispatch happens inside
`ollama_worker:ask/1`, which blocks the Telegram handler on a 30s timeout, so a sensor
doing slow or flaky I/O there would stall the bot. Instead each sensor polls on its own
timer and caches its last reading; `sensor_tool` (a single `read_sensor` tool exposing
every sensor by name) just serves that cache, so dispatch is instant and always
answerable — worst case it reports a stale reading and its age.

- `inky_sensor` is the behaviour: `name/0`, `description/0`, `interval/0`, `init/0`,
  `read/1`, `format/1`, plus optional `read_timeout/0`, `alerts/2`, `keywords/0`.
- `inky_sensor_server` is one generic gen_server hosting any such module, registered
  under the callback module's own name. It owns the timer, the cached last-good reading
  and its age, the consecutive-failure count, and alert edge detection. It runs
  `Mod:read/1` in a throwaway monitored process under `read_timeout/0`, so a wedged
  device or hung `os:cmd/1` costs one bounded stall rather than jamming the server
  permanently.
- `inky_sensor_sup` auto-discovers sensors by `-behaviour(inky_sensor)` attribute, the
  same trick `inky_tools:all/0` uses for tools — adding a sensor is just adding a module.
  The `sensors` app env overrides the list. It is a *separate* supervisor from `inky_sup`
  on purpose: sensors are `transient` under `{one_for_one, 10, 60}`, so a sensor whose
  hardware is missing crash-loops on its own budget instead of blowing `inky_sup`'s
  `{one_for_one, 3, 5}` and taking the bot and `ollama_worker` with it.
- **Alerts are edge-triggered.** `alerts/2` returns one `{Key, Message}` per condition
  currently true; the server messages the user (via `message_user:send/1`) only when a
  Key appears or disappears. A value hovering on a threshold therefore doesn't spam the
  chat. This is the path by which the bot can talk *first*, with no LLM involved.

Two sensors ship today. `host_sensor` is the simple one: uptime, load average, memory, and free
space per mount, on Linux (`/proc`) and macOS (`sysctl`/`vm_stat`), with `df -kP` parsed
identically on both. Every field is gathered defensively — anything unreadable on this
host comes back `undefined` and is left out of the rendered text rather than failing the
whole reading. Its thresholds are re-read from app env each poll so they can be retuned
live with `application:set_env/3` (see `reload.erl`); `mounts`/`interval` are read once at
`init/0`. Configure under the `inky` app env key `host_sensor` — see
`config/sys.config.example`.

`beam_sensor` watches the VM inky itself runs in: memory by category, the
process/port/atom tables against their hard limits, run queue, scheduler utilisation, and
the mailbox depth of `inky`/`ollama_worker`/`message_user`. Two things to know if you
touch it:

- It is the **stateful** example of the behaviour. Scheduler utilisation only means
  anything as a delta, so `read/1` carries the previous `scheduler_wall_time` sample
  forward in its state and the first reading after start reports `undefined`. It also
  filters that sample down to normal schedulers (`Id =< erlang:system_info(schedulers)`)
  — the raw list includes idle dirty-CPU schedulers, which halved the figure and made a
  fully pegged 8-core box report 50% busy.
- The **mailbox depth of `inky` is the metric worth watching**. `ollama_worker:ask/1`
  blocks its caller for up to 30s, so when Ollama slows down the backlog piles up in
  `inky`'s mailbox — and from Telegram's side a wedged bot just looks quiet. A `{down, _}`
  alert means a watched process was absent *at poll time*, i.e. it exhausted its restart
  intensity rather than merely bouncing between polls.

`inky_fmt` holds the shared byte/duration/percentage formatting both sensors use, so
sensor output reads consistently; sensors return raw numbers and leave spelling to it.

**Device tracking** (`track_*`, design in `tracking-plan.md`): where each *device*
(configured or discovered on the network) is (home/away/zone/unknown, plus room). Deliberately not where *people* are.
That's a later layer. `track_sup` (own restart budget, `rest_for_one`) runs a `pg`
scope `track`, then `track_store`, then `track_engine`, `track_away`, `track_new`, then
`track_source_sup`.
- `track_store` starts **Mnesia itself**, in `data/mnesia/<node name>`, because a
  schema is tied to its node name. It creates the tables (`track.hrl` records = tables). It
  re-seeds subjects/devices/identifiers/places from the `track` app env on every boot,
  keeping discovered devices. Records may only grow by *appending* fields: that is
  migrated automatically, and anything else stops startup.
- Sources (`-behaviour(track_source)`, auto-discovered, `enabled/0` gates them) validate
  input with `track:validate_*` and cast `track_engine:observe/3`. `track_erl` is
  registered `track_inbox` (plain Erlang messages, local or from other nodes via `pg`
  group `track_inputs`). `track_lan` sweeps each local subnet with one UDP datagram
  per address (forcing ARP resolution), then pings what ARP knows. Names come from
  `track_mdns` (plain-Erlang reverse mDNS over multicast, legacy-unicast mode, so no
  port 5353 bind), falling back to reverse DNS.
  `track_bt` is its Bluetooth counterpart (on wherever `bluetoothctl` exists; `{bt, false}`
  disables): a `bluetoothctl --timeout 10 scan on` per minute, run as a port, with
  `bluetoothctl info` asked mid-scan for RSSI/type/name (a `[NEW]` line has no RSSI, and
  BlueZ clears RSSI when the scan stops). It sends `{bt, up}` for `{bt, Mac}` identifiers,
  home evidence like `{lan, up}`. It only discovers *stable* addresses (public, or static
  random: top bits 11) heard at `discover_rssi` (-80) or louder; phones' rotating
  addresses are skipped. A phone is tracked by pairing it with the NUC: the kernel then
  resolves its rotating addresses to one identity address. Paired devices are always
  reported (no RSSI floor), and a connected one counts as heard even if silent.
- `bt_tool` (`list_bluetooth`, and `bt_tool:handle/2` in `inky:routes/0` for `/bluetooth`
  and anything asking about Bluetooth devices) shows the raw last scan
  (`track_bt:last_scan/0`), rotating addresses included: name or MAC, maker (SIG company
  id from manufacturer data, else a company service UUID's name), dBm, and
  paired/fixed/rotating. Not the inventory; nothing in it is stored. A device the tracker
  knows is listed by its tracker name. `track_chat` looks a MAC up as `{mac, _}` then
  `{bt, _}`, and takes on an unknown one as `{bt, _}` if the last scan heard it, so
  "call c7:1e:... Blood pressure monitor" names anything `/bluetooth` lists (and, being
  an identifier now, it is reported whatever its RSSI).
- **Auto-discovery**: an unknown identifier from a source in `track:discovery()`
  (default `[lan, erl, bt]`) gets a device with `origin = discovered`, no owner, and the
  identifier itself as its id. Never an atom, since it comes from the network. Config
  claims a discovered identifier by listing it; `track:forget/1` removes one. Code that
  prints a device id must use `track:label/1`, not `atom_to_list/1`.
- **Ownership**: subjects are `person | pet | vehicle | place`. Besides config, they
  can be added and devices assigned over Telegram by `track_chat`, which `inky.erl`
  calls *before* the LLM ("X belongs to Y", "Y is a person", "who owns X",
  "remove owner Y", `/owners`, "I am Wade" then "X is mine", "X is a laptop",
  "X is my phone", "call X Sony TV" / "rename X to Y", "forget device X" / `/forget X`
by name, MAC or IP: discovered devices only, and not while online unless "... anyway",
since the next scan would find it again; `track_store:forget/1` also drops its presence,
keeping its stays). Device kinds come from a fixed word list in `track_chat`
  (`?DEVICE_KINDS`), so chat never creates atoms. It pattern-matches rather than offering a tool,
  because these write state and qwen drops tool calls. It only acts when the device
  or owner is recognised, so ordinary sentences still reach the model. Chat state
  survives reseeds: subjects carry `origin = chat` and aren't cleared; per-device
  owner/kind/name overrides live in `track_owner` (`keep` = not set), re-applied after
  config devices are rewritten (chat beats config); "I am Wade" links a Telegram
  username to a subject in `track_link`, checked after config's `telegram`. Chat writes call `mnesia:sync_log()`, because an abrupt VM
  exit otherwise loses Mnesia's unsynced log. `where_is` with no name summarises per
  owner (`track:subject_status/1`, pure), listing the devices behind each answer.
- `track_engine` writes every observation to a `disk_log` wrap log first, keeps the
  newest evidence per device/slot in ETS, and runs `track_infer` (pure; all the rules
  are there and unit-tested). On a macro/room change it closes and opens a
  `track_stay` and sends `{track, {device, Id}, Event}` to `pg` group `track_events`.
  A 15s tick re-infers everything, because staleness changes state too.
- `track_away` tells the user "X has left" / "X is back" for each `phone` owned by a
  `person` (so chat must have tagged it: "Graviton is my phone"). A phone home and
  unseen for `after_s` (300) is pinged every 2s for `probe_s` (60): any reply keeps it
  home and is fed back as `{lan, up}`; none means left. The probe pings the router
  too, and says nothing if that fails as well (the NUC's own Wi-Fi drops, when every
  device vanishes at once). The decisions are the pure `step/4` and `probed/4`. Not
  persisted: phones unseen at start are `gone` and silent.
- `track_new` (in `track_sup`, after `track_away`) says "New device on the network:
  <name> (<ip>, <mac>)" the first time the tracker discovers a device, with the
  `track_chat` replies that name, claim or forget it. `track_engine` publishes
  `{discovered, Source}` to `track_events` when it creates a device; only `sources`
  (default `[lan]`: Bluetooth hears the neighbours) are told, gathered for `after_s`
  (20s, so the mDNS name can arrive and a fresh store is one message, not twenty).
  Known devices are never new again; a forgotten one is when it reappears. Devices
  named over chat bypass the engine and say nothing. Settings: `{new_devices, ...}`
  in the `track` env, `false` to turn it off.
- `device_tool` (`list_devices`) is the inventory: every known device, online or not,
  with owner, IP and last seen, as a monospace table (online first). Lines are kept
  within 50 characters, because Telegram Desktop wraps wider code blocks and the
  columns fall apart; so no MAC column (unnamed devices are listed by it), short
  times, and long names cut with "…". Any other `{preformatted, _}` table has the same
  limit. `where_is`
  is the "who's home" summary by owner and folds unowned devices into a count, so
  "list all devices" / "what's on the network" need this one. The plain requests ("list
  all devices", "show networked devices", `/devices`) are answered by
  `device_tool:handle/2` in `inky:routes/0`, so they never depend on the model choosing
  the tool; anything more specific goes to the model, which is offered it.
- `track_tool` (`where_is`) and `track_sensor` (pipeline health) plug into the existing
  tool/sensor discovery. `track:where()` prints everything in the shell.

**Health/reconnect logic** in `inky` (`check_polling_health`, every 30s): a watchdog
on pe4kin's long poll, not on traffic (no updates only means nobody wrote). It reads
`pe4kin_receiver`'s `#state{}` with `sys:get_state/2` (pe4kin has no status call;
the record shape is pe4kin 0.2.5's, and an unknown shape is logged, not guessed at)
and restarts polling when the same getUpdates request has been outstanding, or none
has been, for over `?POLL_STALL` (90s; Telegram answers within the 60s long-poll
timeout even when idle). The decision is the pure `inky:poll_check/3`. Restarting
means `stop_http_poll` then `start_http_poll` with `offset` = last update id + 1:
pe4kin refuses a start while it thinks it's polling (`{error, bad_request, _}`), and
crashes on a repeated update id. (A restarted receiver is handled by the supervisor:
see *Supervision tree*.) Why: in Oct 2026 the connection died silently (gun never pings HTTP/2 by default,
and pe4kin hardcodes its `gun:open` options) and the bot was deaf for four days while
the old check logged "restarting" every minute and achieved nothing.

## Erlang style

- **Never use the `catch Expr` expression.** It is deprecated (a warning on newer OTP,
  turned on here by `warn_deprecated_catch` in `rebar.config`) and swallows every class
  of error alike. Use `try ... catch ... end`, catching only what is expected:
  `try port_close(Port) catch error:badarg -> ok end`,
  `try gen_server:stop(Name) catch exit:_ -> ok end`. A bare `catch` keyword inside
  `try` is fine; the standalone expression is not.

## Known rough edges worth flagging if touched

- Logging is `io:format` throughout (journald captures stdout). Moving to `logger`
  would give levels and metadata, but changes every log line people grep for.
- `fact_rules` resolves a weekday against the *future* even for past tense ("I fixed
  the pump on Tuesday", said on a Saturday, becomes the coming Tuesday), and stores
  questions and greetings ("what is the weather?", "hello") as facts.
