#!/bin/sh
# Connect to the NUC's inky node from another machine over Erlang distribution.
#
#   scripts/inky-remote.sh check        can we reach it? (exit 0 = yes)
#   scripts/inky-remote.sh console      a remote shell (remsh) on the node. Leave with
#                                       Ctrl-G then q: q(). runs on the node and stops the bot
#   scripts/inky-remote.sh shell        the same remsh, reading expressions from stdin:
#                                       echo 'node().' | scripts/inky-remote.sh shell
#                                       End of input ends only this side.
#   scripts/inky-remote.sh hot [FILE..] send the sources that differ from the node's copy
#                                       (~/inky), plus FILEs, and have the node compile,
#                                       load, and start/restart what they need (make hot)
#
# No ssh after the first run, and no epmd: the node listens on the fixed port in
# config/vm.args and this client goes straight to it (-erl_epmd_port), as a hidden
# node that doesn't listen itself (-dist_listen false). The node is inky@NODE_HOST,
# and NODE_HOST is mapped to the NUC's address with a private inetrc, so nothing
# needs to resolve "fedora". check and hot run scripts/inky_remote_client.erl.
#
# The cookie is the one thing distribution can't fetch: it is read once over ssh and
# kept in $COOKIE_FILE (mode 600). Delete that file if the NUC's cookie changes.
# INKY_COOKIE overrides it.
set -eu

NUC=${NUC:-bot@192.168.1.163}
NUC_IP=${NUC_IP:-${NUC#*@}}
NODE_HOST=${NODE_HOST:-fedora}
NODE=inky@$NODE_HOST
REL_DIR=${REL_DIR:-inky-release}
VSN=${VSN:-0.1.0}
SRC_DIR=${SRC_DIR:-inky}
HOT_RESTART=${HOT_RESTART:-yes}
COOKIE_FILE=${COOKIE_FILE:-$HOME/.config/inky/cookie}

here=$(cd "$(dirname "$0")/.." && pwd)
PORT=${DIST_PORT:-$(awk '$1 == "-kernel" && $2 == "inet_dist_listen_min" {print $3}' "$here/config/vm.args")}
[ -n "$PORT" ] || { echo "no inet_dist_listen_min in config/vm.args" >&2; exit 1; }

cookie() {
    if [ -n "${INKY_COOKIE:-}" ]; then echo "$INKY_COOKIE"; return; fi
    if [ ! -s "$COOKIE_FILE" ]; then
        mkdir -p "$(dirname "$COOKIE_FILE")"
        c=$(ssh "$NUC" "grep '^-setcookie' $REL_DIR/releases/$VSN/vm.args | cut -d' ' -f2")
        [ -n "$c" ] || { echo "couldn't read the cookie from $NUC" >&2; exit 1; }
        (umask 077; echo "$c" > "$COOKIE_FILE")
    fi
    cat "$COOKIE_FILE"
}

inetrc=$(mktemp "${TMPDIR:-/tmp}/inky-inetrc.XXXXXX")
trap 'rm -f "$inetrc"' EXIT
ip_tuple=$(echo "$NUC_IP" | tr . ,)
printf '{host, {%s}, ["%s"]}.\n{lookup, [file, native]}.\n' "$ip_tuple" "$NODE_HOST" > "$inetrc"

COOKIE=$(cookie)
client() {
    erl -sname "remote$$" -hidden -setcookie "$COOKIE" \
        -start_epmd false -erl_epmd_port "$PORT" -dist_listen false \
        -kernel inetrc "\"$inetrc\"" "$@"
}

# Compiles the client module in this node and runs it; from the repo root, where
# hot reads the sources. reload too, for the fingerprint/2 the node compares with.
run_client() {
    cd "$here"
    client -noshell -eval '
        [begin
             {ok, M, B} = compile:file(F, [binary, report]),
             {module, M} = code:load_binary(M, F, B)
         end || F <- ["src/core/reload.erl", "scripts/inky_remote_client.erl"]],
        inky_remote_client:main(init:get_plain_arguments()).' -extra "$@"
}

export NODE NUC_IP PORT SRC_DIR HOT_RESTART
case ${1:-check} in
    check)   run_client check ;;
    hot)     shift; run_client hot "$@" ;;
    console|shell) client -remsh "$NODE" ;;
    *)       echo "usage: $0 check | console | shell | hot [FILE..]" >&2; exit 2 ;;
esac
