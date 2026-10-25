# Deploy inky to the NUC.
#
#   make deploy        code-only update: build on the NUC, swap lib/inky-*, restart
#   make deploy-full   whole release (needed after sys.config or dependency changes)
#   make status | logs | restart | stop | start
#   make version       which deploy the NUC is running
#
# The release is built ON the NUC, not here: a prod release bundles ERTS and
# hackney's QUIC NIF, both of which must be built for Linux. The installed copy
# in ~/inky-release keeps its own data/ and random Erlang cookie across deploys.
#
# Override on the command line, e.g. `make deploy NUC=bot@10.0.0.5`.
# Run on the NUC itself (hostname fedora), nothing goes over ssh.
# SSH reuses one connection per run, so a password is asked for once.
# (macOS ships GNU Make 3.81: no .ONESHELL, so recipes are single shell lines.)

NUC      ?= bot@192.168.1.91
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

RSYNC_EXCLUDES = --exclude _build --exclude data --exclude logs --exclude log \
                 --exclude .git --exclude '*.beam' --exclude erl_crash.dump

.PHONY: deploy deploy-full stamp sync build status version logs restart stop start test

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

# Only the inky application changes, so the runtime, vm.args (cookie),
# sys.config and data/ are left alone. The boot files must come too: the
# release runs in embedded mode, which loads only the modules its boot
# script lists, so without them a NEW module is silently never loaded.
deploy: test build
	$(SSH) '$(REMOTE) set -e; \
	  test -d $(REL_DIR)/lib/inky-$(VSN) || { echo "no release installed yet: run make deploy-full"; exit 1; }; \
	  rsync -a --delete $(SRC_DIR)/_build/prod/rel/inky/lib/inky-$(VSN)/ $(REL_DIR)/lib/inky-$(VSN)/; \
	  rsync -a --exclude vm.args --exclude sys.config \
	    $(SRC_DIR)/_build/prod/rel/inky/releases/$(VSN)/ $(REL_DIR)/releases/$(VSN)/; \
	  $(INSTALL_UNIT) \
	  systemctl --user restart inky'
	@$(MAKE) --no-print-directory status

# The whole release, including ERTS: stop first, because a running beam.smp
# can't be overwritten ("Text file busy"). Keeps the existing cookie, or
# makes a random one on first install, so distribution isn't open to the LAN
# on the default "inky".
deploy-full: test build
	$(SSH) '$(REMOTE) set -e; \
	  VMARGS=$(REL_DIR)/releases/$(VSN)/vm.args; \
	  COOKIE=$$(grep -s "^-setcookie" $$VMARGS | cut -d" " -f2 || true); \
	  if [ -z "$$COOKIE" ] || [ "$$COOKIE" = inky ]; then COOKIE=$$(head -c 24 /dev/urandom | base64 | tr -dc A-Za-z0-9); fi; \
	  systemctl --user stop inky || true; \
	  pkill -9 -x epmd 2>/dev/null || true; \
	  mkdir -p $(REL_DIR); \
	  cp -a $(SRC_DIR)/_build/prod/rel/inky/. $(REL_DIR)/; \
	  sed -i "s/^-setcookie .*/-setcookie $$COOKIE/" $$VMARGS; \
	  chmod 600 $$VMARGS $(REL_DIR)/releases/$(VSN)/sys.config; \
	  $(INSTALL_UNIT) \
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
