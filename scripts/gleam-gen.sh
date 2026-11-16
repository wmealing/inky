#!/bin/sh
# Compile gleam/ (inky's Gleam modules and gleam_stdlib) to Erlang source in
# src/gleam/ (src/gleam/stdlib/ for the stdlib), which is then built like any
# other source: by rebar3, by make hot on the NUC's own compiler, by the NUC's
# release build. The output is committed, so only the machine editing .gleam
# files needs Gleam.
#
# It regenerates only in a git checkout with Gleam installed. Anywhere else
# it builds what's committed: ~/inky on the NUC (deploys rsync without .git)
# has Gleam too, but regenerating there would fetch the stdlib from Hex over
# its flaky Wi-Fi during a deploy, and with its own Gleam version.
#
# Only files whose contents changed are rewritten, so rebar3 doesn't
# recompile the rest. Run from the repo root (rebar3's hooks do).
set -e

if [ ! -d .git ] || ! command -v gleam >/dev/null 2>&1; then
    [ -d src/gleam ] && exit 0
    echo "gleam-gen: src/gleam/ is missing, and this isn't a git checkout with gleam installed" >&2
    exit 1
fi

cd gleam
gleam deps download >/dev/null
rm -rf build/gen
mkdir -p build/gen
gleam compile-package --target erlang --no-beam --no-dev \
    --package build/packages/gleam_stdlib --out build/gen/gleam_stdlib --lib build/gen
gleam compile-package --target erlang --no-beam --no-dev \
    --package . --out build/gen/inky --lib build/gen
cd ..

mkdir -p src/gleam/stdlib
# --exclude '*' also keeps --delete away from src/gleam/stdlib/.
rsync -rc --delete --include '*.erl' --exclude '*' \
    gleam/build/gen/gleam_stdlib/_gleam_artefacts/ src/gleam/stdlib/
rsync -rc --delete --include '*.erl' --exclude '*' \
    gleam/build/gen/inky/_gleam_artefacts/ src/gleam/
