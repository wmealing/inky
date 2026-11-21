# Deploy inky to the NUC.
#
#   make deploy        code-only update: build on the NUC, swap lib/inky-*, restart
#   make deploy-full   whole release (needed after sys.config or dependency changes)
#   make status | logs | restart | stop | start
#   make version       which deploy the NUC is running
#                      (both deploys also link ~/bin/process-todo.sh to todo/)
#   make install-netwatch  install/update the Wi-Fi watchdog (root; asks for sudo)
#   make remote-check | remote-console   reach the NUC's node over Erlang distribution
#   make hot           hot-load changed source into the running node (test loop)
#   make local-start | local-stop | local-restart | local-status | local-logs | local-console
#                      run inky on THIS machine instead (see below)
#
# The release is built ON the NUC, not here: a prod release bundles ERTS and
# hackney's QUIC NIF, both of which must be built for Linux. The installed copy
# in ~/inky-release keeps its own data/ and random Erlang cookie across deploys.
#
# Override on the command line, e.g. `make deploy NUC=bot@10.0.0.5`.
# Run on the NUC itself (hostname fedora), nothing goes over ssh.
# SSH reuses one connection per run, so a password is asked for once.
# (macOS ships GNU Make 3.81: no .ONESHELL, so recipes are single shell lines.)

NUC      ?= bot@192.168.1.163
SRC_DIR  ?= inky
REL_DIR  ?= inky-release
VSN      ?= 0.1.0

SSH_OPTS = -o ControlMaster=auto -o ControlPath=$(HOME)/.ssh/cm-%C -o ControlPersist=60s
REMOTE   = export PATH=$$HOME/.local/bin:$$PATH;

# Run on the NUC itself (hostname NUC_HOSTNAME), the remote steps run
# locally instead of over ssh, from $HOME just as an ssh login would.
# `make deploy LOCAL=no' forces ssh anyway.
NUC_HOSTNAME ?= fedora
ifeq ($(shell hostname -s),$(NUC_HOSTNAME))
LOCAL ?= yes
endif

ifeq ($(LOCAL),yes)
SSH = cd "$$HOME" && sh -c
export PATH := $(HOME)/.local/bin:$(PATH)
else
SSH = ssh $(SSH_OPTS) $(NUC)
endif

RSYNC_EXCLUDES = --exclude _build --exclude data --exclude conversations --exclude logs --exclude log \
                 --exclude .git --exclude '*.beam' --exclude erl_crash.dump --exclude /gleam/build --exclude /src/gleam --exclude /creds

.PHONY: deploy deploy-full stamp sync build status version logs restart stop start test \
        install-netwatch netwatch-logs remote-check remote-console hot \
        local-release local-start local-stop local-restart local-status local-logs local-console

# Same checks as a local build, so a broken tree never reaches the NUC.
test:
	rebar3 eunit

# The version string the bot reports (inky_version): deploy time, git
# commit, and ", modified" if the tree had uncommitted changes. Outside a
# git checkout (~/inky on the NUC has no .git) it names the host instead.
stamp:
	@if git rev-parse --short HEAD >/dev/null 2>&1; then \
	  printf '%s (git %s%s)\n' "$$(date '+%Y-%m-%d %H:%M')" "$$(git rev-parse --short HEAD)" \
	    "$$(test -z "$$(git status --porcelain)" || echo ', modified')"; \
	else \
	  printf '%s (no git, built on %s)\n' "$$(date '+%Y-%m-%d %H:%M')" "$$(hostname -s)"; \
	fi > priv/version
	@echo "version: $$(cat priv/version)"

# On the NUC, already in ~/$(SRC_DIR): nothing to copy.
sync: stamp
ifeq ($(LOCAL),yes)
	@if [ "$$(pwd -P)" = "$$(cd "$$HOME/$(SRC_DIR)" 2>/dev/null && pwd -P)" ]; then \
	  echo "already in ~/$(SRC_DIR): nothing to sync"; \
	else \
	  rsync -a --delete $(RSYNC_EXCLUDES) ./ "$$HOME/$(SRC_DIR)/"; \
	fi
else
	rsync -az --delete -e "ssh $(SSH_OPTS)" $(RSYNC_EXCLUDES) ./ $(NUC):$(SRC_DIR)/
endif

build: sync
	$(SSH) '$(REMOTE) cd $(SRC_DIR) && rebar3 as prod release'

# The systemd unit is tracked in systemd/ and arrives with the source, so
# install it from there, reloading systemd only when it changed. Linger is
# what starts the user manager, and so the bot, at boot with no login.
UNIT_DIR     = .config/systemd/user
INSTALL_UNIT = mkdir -p $(UNIT_DIR); \
  cmp -s $(SRC_DIR)/systemd/inky.service $(UNIT_DIR)/inky.service || { \
    cp $(SRC_DIR)/systemd/inky.service $(UNIT_DIR)/inky.service; \
    systemctl --user daemon-reload; systemctl --user enable inky; echo "installed inky.service"; }; \
  loginctl show-user "$$(id -un)" -p Linger | grep -q =yes || \
    echo "!! linger is off: the bot will not start at boot until someone logs in (loginctl enable-linger)";

# ~/bin/process-todo.sh is a link to the todo runner that arrives with the
# source (todo/), so it is always the deployed version. Made, or a plain
# file there replaced, only when it isn't that link already.
TODO_LINK    = $$HOME/$(SRC_DIR)/todo/process-todo.sh
INSTALL_TODO = mkdir -p bin; \
  [ "$$(readlink bin/process-todo.sh)" = "$(TODO_LINK)" ] || { \
    ln -sfn "$(TODO_LINK)" bin/process-todo.sh; echo "linked ~/bin/process-todo.sh -> $(TODO_LINK)"; };

# vm.args comes from config/vm.args (the fixed distribution port that
# scripts/inky-remote.sh connects to) with the installed cookie put back:
# READ_COOKIE takes the existing random one, or makes one on first install
# (or if it's still the default "inky", which anyone on the LAN could guess),
# and INSTALL_VMARGS writes the built vm.args with it.
VMARGS         = $(REL_DIR)/releases/$(VSN)/vm.args
READ_COOKIE    = COOKIE=$$(grep -s "^-setcookie" $(VMARGS) | cut -d" " -f2 || true); \
  if [ -z "$$COOKIE" ] || [ "$$COOKIE" = inky ]; then COOKIE=$$(head -c 24 /dev/urandom | base64 | tr -dc A-Za-z0-9); fi;
INSTALL_VMARGS = cp $(SRC_DIR)/_build/prod/rel/inky/releases/$(VSN)/vm.args $(VMARGS); \
  sed -i "s/^-setcookie .*/-setcookie $$COOKIE/" $(VMARGS); chmod 600 $(VMARGS);

# Only the inky application and vm.args change, so the runtime, sys.config
# and data/ are left alone. The boot files must come too: the
# release runs in embedded mode, which loads only the modules its boot
# script lists, so without them a NEW module is silently never loaded.
deploy: test build
	$(SSH) '$(REMOTE) set -e; \
	  test -d $(REL_DIR)/lib/inky-$(VSN) || { echo "no release installed yet: run make deploy-full"; exit 1; }; \
	  rsync -a --delete $(SRC_DIR)/_build/prod/rel/inky/lib/inky-$(VSN)/ $(REL_DIR)/lib/inky-$(VSN)/; \
	  rsync -a --exclude vm.args --exclude sys.config \
	    $(SRC_DIR)/_build/prod/rel/inky/releases/$(VSN)/ $(REL_DIR)/releases/$(VSN)/; \
	  $(READ_COOKIE) \
	  $(INSTALL_VMARGS) \
	  $(INSTALL_UNIT) \
	  $(INSTALL_TODO) \
	  systemctl --user restart inky'
	@$(MAKE) --no-print-directory status

# The whole release, including ERTS: stop first, because a running beam.smp
# can't be overwritten ("Text file busy"). The cookie is read before the
# copy overwrites vm.args.
deploy-full: test build
	$(SSH) '$(REMOTE) set -e; \
	  $(READ_COOKIE) \
	  systemctl --user stop inky || true; \
	  pkill -9 -x epmd 2>/dev/null || true; \
	  mkdir -p $(REL_DIR); \
	  cp -a $(SRC_DIR)/_build/prod/rel/inky/. $(REL_DIR)/; \
	  $(INSTALL_VMARGS) \
	  chmod 600 $(REL_DIR)/releases/$(VSN)/sys.config; \
	  $(INSTALL_UNIT) \
	  $(INSTALL_TODO) \
	  systemctl --user start inky'
	@$(MAKE) --no-print-directory status

# Fails (non-zero) if the service isn't running, e.g. because a hand-started
# `bin/inky foreground` holds the node name.
status:
	@$(SSH) 'sleep 5; systemctl --user --no-pager status inky | head -5; \
	  if journalctl --user -u inky --since "-30s" | grep -q "seems to be in use"; then \
	    echo "!! node name inky@$$(hostname -s) is held by another node (a hand-started bin/inky?)"; \
	    ps -eo pid,lstart,tty,args | grep "[i]nky-release/bin/inky -Bd" | cut -c1-120; exit 1; fi; \
	  systemctl --user is-active --quiet inky && echo "version: $$($(REL_DIR)/bin/inky eval "binary_to_list(inky_version:get())." | tr -d \")"'

# What the running node reports (its version is read once at start).
version:
	@$(SSH) '$(REL_DIR)/bin/inky eval "binary_to_list(inky_version:get())." | tr -d \"'

logs:
	$(SSH) 'journalctl --user -u inky -f'

restart stop start:
	$(SSH) 'systemctl --user $@ inky'

# The Wi-Fi watchdog (systemd/net-watchdog.sh): a root system service, not
# part of inky. The bot user deliberately has no sudo, so this logs in as
# ADMIN (your own account) with a terminal (-t) for the sudo password.
ADMIN ?= wmealing@$(lastword $(subst @, ,$(NUC)))
NETWATCH_INSTALL = sudo install -m 755 net-watchdog.sh /usr/local/sbin/net-watchdog && \
  sudo install -m 644 net-watchdog.service /etc/systemd/system/net-watchdog.service && \
  { sudo restorecon /usr/local/sbin/net-watchdog /etc/systemd/system/net-watchdog.service 2>/dev/null; true; } && \
  sudo systemctl daemon-reload && sudo systemctl enable net-watchdog && sudo systemctl restart net-watchdog && \
  systemctl --no-pager status net-watchdog | head -5

install-netwatch:
ifeq ($(LOCAL),yes)
	cd systemd && $(NETWATCH_INSTALL)
else
	scp $(SSH_OPTS) systemd/net-watchdog.sh systemd/net-watchdog.service $(ADMIN):/tmp/
	ssh -t $(SSH_OPTS) $(ADMIN) 'cd /tmp && $(NETWATCH_INSTALL); rm -f /tmp/net-watchdog.sh /tmp/net-watchdog.service'
endif

netwatch-logs:
	$(SSH) 'journalctl -u net-watchdog -f'

# --- Erlang distribution from this machine -----------------------------------
#
# scripts/inky-remote.sh connects straight to the node's fixed port (config/vm.args),
# no epmd, mapping NUC_HOSTNAME to the NUC's address. The cookie is fetched over ssh
# the first time and kept in ~/.config/inky/cookie.

REMOTE_ENV = NUC=$(NUC) NODE_HOST=$(NUC_HOSTNAME) REL_DIR=$(REL_DIR) VSN=$(VSN)

remote-check:
	@$(REMOTE_ENV) scripts/inky-remote.sh check

# Leave with Ctrl-G then q: q(). runs on the NUC and stops the bot.
remote-console:
	@$(REMOTE_ENV) scripts/inky-remote.sh console

# The test loop, all over Erlang distribution (scripts/inky-remote.sh hot, no
# ssh): send the sources that differ from the node's ~/inky, have the node
# compile and hot-load them, then restart those modules' processes, and only
# those, so they start on the new code. No tests, no service restart.
# FILES=src/x/y.erl loads those whether changed or not; RESTART=no just loads.
# New sensors and track sources are started too. Deleted modules, config and
# deps still need a make deploy. Gleam modules are compiled to Erlang
# here first (scripts/gleam-gen.sh) and sent as Erlang.
RESTART ?= yes
hot:
	@scripts/gleam-gen.sh
	@$(REMOTE_ENV) SRC_DIR=$(SRC_DIR) HOT_RESTART=$(RESTART) scripts/inky-remote.sh hot $(FILES)

# --- Running here instead of on the NUC -------------------------------------
#
# A dev-mode release in _build/default/rel/inky, using this checkout's
# config/sys.config and the local Ollama. It runs from the release root, so
# its state (data/: Mnesia, memory, reminders, logs) lives in _build/default/rel/inky/data,
# separate from the NUC's. Only one copy of the bot may poll Telegram at once:
# stop the NUC's before starting this, and this before the NUC comes back.

LOCAL_REL = _build/default/rel/inky
LOCAL_BIN = $(LOCAL_REL)/bin/inky

local-release: stamp
	rebar3 release
	@curl -sf -m 2 http://localhost:11434/api/tags >/dev/null || \
	  echo "!! Ollama isn't answering on localhost:11434 (start it with: ollama serve)"

local-start: local-release
	@if $(LOCAL_BIN) ping >/dev/null 2>&1; then echo "already running: make local-restart"; exit 1; fi
	$(LOCAL_BIN) daemon
	@$(MAKE) --no-print-directory local-status

local-stop:
	$(LOCAL_BIN) stop

local-restart: local-release
	-$(LOCAL_BIN) stop
	$(LOCAL_BIN) daemon
	@$(MAKE) --no-print-directory local-status

# The node takes a moment to boot, so ping a few times before giving up.
local-status:
	@for i in 1 2 3 4 5 6 7 8 9 10; do $(LOCAL_BIN) ping >/dev/null 2>&1 && break; sleep 1; done; \
	  if $(LOCAL_BIN) ping >/dev/null 2>&1; then \
	    echo "running, version: $$($(LOCAL_BIN) eval "binary_to_list(inky_version:get())." | tr -d \")"; \
	  else echo "not running"; exit 1; fi

# The daemon's console output. run_erl rotates through erlang.log.1..5, so
# follow whichever was written last. Ctrl-C to stop.
local-logs:
	tail -F "$$(ls -t $(LOCAL_REL)/log/erlang.log.* | head -1)"

# Foreground with an interactive shell, for when you want to poke at it.
# q(). or Ctrl-C twice to quit (and so stop the bot).
local-console: local-release
	$(LOCAL_BIN) console
