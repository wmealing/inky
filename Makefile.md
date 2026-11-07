# Makefile: deploying inky to the NUC

Run every target **from the Mac**, in the repo directory, as your normal user. A root
shell (prompt ending in `#`) fails with `Error 126` and would leave root-owned files
in `_build`.

```bash
cd ~/Projects/erlang/inky
make deploy
```

SSH logs in to `bot` with a key, so no password is asked for. Each run reuses one
connection.

## Running it on the NUC itself

The same targets work on the NUC, from `~/inky`:

```bash
ssh bot@192.168.1.91
cd ~/inky && make deploy
```

When the hostname is `fedora`, nothing goes over ssh: the remote steps run
locally, from `$HOME` as an ssh login would, with `~/.local/bin` on the PATH (for
`rebar3`). Run from `~/inky`, there is nothing to sync. Run from another checkout,
it is rsynced into `~/inky` as from the Mac.

- **Edits made directly in `~/inky` are lost** on the next deploy from the Mac,
  which overwrites that directory.
- **Version string:** `~/inky` has no `.git`, so the version reads
  `2026-10-22 02:37 (no git, built on fedora)`.
- **Overrides:** a different hostname is set with `NUC_HOSTNAME=...`.
  `LOCAL=no` forces ssh.

## Targets

| Target | What it does |
|---|---|
| `make deploy` | The usual one. Runs the tests locally, syncs the source, builds on the NUC, swaps in the new code, restarts, checks status. |
| `make deploy-full` | Installs the whole release, Erlang runtime included. Needed for a first install, or after changing `config/sys.config` or dependencies (`rebar.config`). |
| `make version` | Which deploy the NUC is running, e.g. `2026-10-22 14:05 (git 29128c4, modified)`. |
| `make status` | Is the service running? Fails, and says why, if a hand-started `bin/inky` holds the node name. |
| `make logs` | Follows the bot's log (`journalctl -f`). Ctrl-C to stop. |
| `make restart` / `make stop` / `make start` | `systemctl --user ... inky` on the NUC. |
| `make test` | Just the local tests (`rebar3 eunit`). |
| `make remote-check` | Connects to the NUC's node over Erlang distribution and checks it's running inky. |
| `make remote-console` | An Erlang shell on the NUC's node, from the Mac. |
| `make hot` | The test loop: syncs the source, has the running node compile and hot-load what changed, and restarts only those modules' processes. No tests, no service restart. `FILES=src/x/y.erl` loads those files; `RESTART=no` skips the restarts. |
| `make sync` / `make build` | The first steps of a deploy on their own: copy the source / copy and build. Nothing is installed. |

## What `make deploy` does

1. **`rebar3 eunit` on the Mac.** A failing test stops the deploy before anything
   reaches the NUC.
2. **Stamps the version.** Writes `priv/version` (gitignored): the deploy's local
   date and time, the git commit, and `, modified` if there were uncommitted changes.
   The bot reads it once at start, sends it in its start and shutdown messages, and
   answers `/version` (or "what version are you running?") with it.
3. **`rsync` the source** to `~/inky` on the NUC. It skips `_build`, `data`, logs and
   `.git`. Your `config/sys.config` (bot token, API keys) is copied.
4. **`rebar3 as prod release` on the NUC.** The release is built there, not on the
   Mac, because it bundles the Erlang runtime and hackney's QUIC NIF, both of which
   must be compiled for Linux.
5. **Swaps the code into `~/inky-release`:**
   - `lib/inky-0.1.0`: the compiled code.
   - The boot files in `releases/0.1.0`. The release runs in embedded mode, which
     loads only the modules its boot script lists. Without fresh boot files, a
     *new* module would never load.
   - `vm.args` from `config/vm.args`, with the installed random cookie put back
     (one is made if there is none). `sys.config` is left alone.
   - **The systemd unit:** `systemd/inky.service` from the repo goes to
     `~/.config/systemd/user/`. If it changed, systemd is reloaded and the unit
     re-enabled. A warning is printed if linger is off for `bot`, since without
     linger the bot only starts once someone logs in.
6. **`systemctl --user restart inky`**, then `make status`, which prints the running
   version.

## What `make deploy-full` does

Same steps 1–4, then:
- **Stops the service first.** A running VM's files can't be overwritten ("Text file
  busy").
- **Copies the whole release** over `~/inky-release`.
- **Installs the systemd unit**, the same way `make deploy` does.
- **Puts the cookie back.** It keeps the existing random one, or makes a new one if
  there is none or it's still the default `inky`.
- **Starts the service.**

## What is never touched

- **`~/inky-release/data`:** the Mnesia database (devices, owners, history) and the
  facts store.
- **The random cookie** in `releases/0.1.0/vm.args`. Erlang distribution is
  reachable from the LAN, so it must not be the guessable default. `bin/inky
  remote_console` and `bin/inky eval` read it from there, so they still work.

## Connecting to the node from the Mac

The node `inky@fedora` listens for Erlang distribution on a fixed port, 4370
(`-kernel inet_dist_listen_min/max` in `config/vm.args`), inside the 1025-65535 the
NUC's firewall zone allows. `scripts/inky-remote.sh` connects straight to that port,
without epmd (whose 4369 the firewall blocks), as a hidden node. It maps `fedora` to
the NUC's address with its own inetrc, so you don't need an `/etc/hosts` entry.

| Command | What it does |
|---|---|
| `make remote-check` | Is the node reachable and running inky? |
| `make remote-console` | A remote shell (remsh) on the node. |
| `scripts/inky-remote.sh shell` | The same remsh, reading expressions from stdin. End of input ends only your side: `echo 'inky_version:get().' \| scripts/inky-remote.sh shell`. |
| `make hot` | Hot-load source changes (below). |

Once connected there's no need for ssh. The journal, for example, is
`os:cmd("journalctl --user -u inky --since -5min")` in the shell.

- **Cookie:** fetched over ssh from the installed `vm.args` the first time, then kept in
  `~/.config/inky/cookie` (mode 600). Delete that file if the cookie ever changes.
  `INKY_COOKIE=...` overrides it.
- **Leaving the console:** Ctrl-G then `q`. `q().` runs on the NUC and stops the bot
  (systemd doesn't restart it after a clean exit).
- **When the check fails**, it says which step failed: the port (firewall, the bot is
  down, or the new `vm.args` hasn't been deployed yet), the handshake (cookie or node
  name, also logged in the NUC's journal), or inky itself.
- **Security:** anyone on the LAN who has the cookie gets a full shell as `bot`. The
  cookie is the only lock: distribution isn't encrypted.
- `test/remote_dist_tests.erl` runs both ends on this machine with the same flags.

### Hot-loading (`make hot`)

Everything goes over the distribution connection, with no ssh or rsync
(`scripts/inky_remote_client.erl`, run by `scripts/inky-remote.sh hot`):
1. **What changed:** `reload:hashes/1` on the node gives the md5 of each source in its
   copy, `~/inky`. The client sends every local `src/**/*.erl` and `include/**/*.hrl`
   that differs, plus any `FILES=`, changed or not.
2. **Compiling:** `reload:hot/2` stages them, compiles (every module if a `.hrl`
   changed) and loads. The release has no compiler, so the node finds and borrows the
   NUC's own OTP one (asdf); `reload` checks it has the release's ERTS. Everything is
   compiled before anything is loaded, so one error loads nothing.
3. **Saving the source:** only once everything compiled are the sources written into
   `~/inky`. So a failed run changes nothing, and the next one sees the same
   differences. The beams also go into `~/inky-release`, so a restart keeps them until
   the next deploy replaces them.

Then `reload:restart/1` restarts the processes of the reloaded modules, and only
those, so each starts afresh on the new code, `init/1` included. Without that a
gen_server already runs its new callbacks, but on the state its old `init/1` built. A
process counts as the module's if it was started from it (gen_server, or supervisor:
its whole subtree restarts), is registered under its name (a sensor's server), or is
still running its old code. Supervised processes go through their supervisor
(`terminate_child` then `restart_child`). That is a clean shutdown and doesn't count
towards the restart intensity: `inky_sup` allows 3 in 5s, so killing a few at once
would take the whole bot down. Unsupervised processes are killed. A restart loses
that process's in-memory state, e.g. `ollama_worker`'s conversation.
`make hot RESTART=no` only loads.

**New modules** work too:
- **Starting:** a new sensor or track source is started under its running supervisor
  (`reload:start_new/1`, which respects the `sensors` setting and a source's
  `enabled/0`). A new tool or controller is offered from the next message.
- **Discovery:** `inky_plugins` finds modules by the beams in inky's `ebin` rather
  than `inky.app`'s list, which the new module isn't in.
- **After a restart:** the release runs in embedded mode, which loads only the boot
  script's modules, so `inky_app:start/2` loads every beam in `ebin` first.

It doesn't replace a deploy for:
- **Deleted modules:** `make hot` reports them ("gone") but leaves them loaded, and a
  deleted sensor keeps running. A deploy removes the beam.
- **`sys.config`, dependencies, `vm.args`, the systemd unit.**
- **The tests:** `make hot` doesn't run them. `make deploy` does.

## Settings

Override any of these on the command line, e.g. `make deploy NUC=bot@10.0.0.5`:

| Variable | Default | Meaning |
|---|---|---|
| `NUC` | `bot@192.168.1.91` | SSH target |
| `SRC_DIR` | `inky` | Source/build directory on the NUC (relative to `~`) |
| `REL_DIR` | `inky-release` | Installed release on the NUC |
| `VSN` | `0.1.0` | Release version (must match `rebar.config`) |
| `NUC_HOSTNAME` | `fedora` | On a host with this name, run locally instead of over ssh |
| `LOCAL` | `yes` on the NUC | `no` forces ssh |

## On the NUC

Both the bot and Ollama run as **user services** of `bot`. Linger is on, so they
keep running without a login and start at boot.

`inky.service` is tracked in `systemd/` and installed by every deploy, so edit it
there: changes made on the NUC are overwritten. At boot the user manager starts
before the Wi-Fi is up, and a user unit can't wait on the system
`network-online.target`. The unit therefore runs `nm-online -t 60` before starting
the bot. If that times out, the bot starts anyway and `Restart=on-failure` retries
every 10s. (`ollama.service` is still hand-made on the NUC. It only listens on
localhost, so it doesn't need the network.)

```bash
systemctl --user status inky ollama
journalctl --user -u inky -f
```

**Don't start inky by hand** with `bin/inky foreground` or `bin/inky stop`/`start`
while the service is enabled. A second node takes the name `inky@fedora`, and
systemd's own node then fails to start and crash-loops until the hand-started one
exits. Use `systemctl --user restart|stop|start inky` (or the make targets).
`make status` detects this case.

To see the running version on the NUC itself:

```bash
~/inky-release/bin/inky eval 'inky_version:get().'
```

The NUC's tools live in `~/.local` (no sudo): `rebar3`, a prebuilt `cmake` (hackney
needs it), and Ollama.

## Notes

- **Old make:** macOS ships GNU Make 3.81, so the Makefile avoids newer features.
  Each remote step is one shell line.
- **Version bumps:** changing the release version means updating `VSN` too.

## Running it locally instead (NUC down)

These run inky on the Mac itself, as a dev-mode release in `_build/default/rel/inky`,
with this checkout's `config/sys.config` and the local Ollama (`ollama serve`).

| Target | What it does |
|---|---|
| `make local-start` | Builds, warns if Ollama isn't up, starts the bot in the background. |
| `make local-stop` / `make local-restart` | Stops it / rebuilds and restarts it. |
| `make local-status` | Running or not, and its version. |
| `make local-logs` | Follows its console output. Ctrl-C to stop. |
| `make local-console` | Runs it in the foreground with an Erlang shell. Quitting stops the bot. |

- **Only one copy may run.** Telegram hands each update to one poller, so stop the
  local bot before the NUC's comes back.
- **Separate state.** It keeps its own `data/` (Mnesia, facts, logs) inside
  `_build/default/rel/inky`, so `rm -rf _build` loses it.
- **SmartThings.** The refresh token changes on every refresh. If the local bot
  refreshes using the `refresh_token` in `config/sys.config`, the NUC's saved token
  stops working, and the other way round. Expect to redo the OAuth bootstrap on
  whichever side refreshes second.

## Wi-Fi watchdog

The NUC is on a USB MT7601U Wi-Fi dongle (driver `mt7601u`) that wedges.
`systemd/net-watchdog.sh` runs as a root system service, separate from inky. It pings
the router (`192.168.1.1`) every 20s. After 2 minutes with no answer it stops
NetworkManager, reloads `mt7601u`, and starts NetworkManager again. If the module
won't unload, it resets the dongle on USB instead. It does at most 4 resets an hour.

| Target | What it does |
|---|---|
| `make install-netwatch` | Installs or updates it. Logs in as `ADMIN` (default `wmealing@<NUC>`) and asks for your sudo password, because `bot` has no sudo. |
| `make netwatch-logs` | Follows its log (`journalctl -u net-watchdog -f`). |

To change the settings, put them in `/etc/default/net-watchdog` on the NUC, e.g.
`FAIL_AFTER=180`, then run `sudo systemctl restart net-watchdog`.
