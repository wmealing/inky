#!/bin/sh
# Compile gleam/ (inky's Gleam modules and the Gleam packages they use) to
# Erlang source in src/gleam/ (src/gleam/deps/<package>/ for the packages:
# gleam_stdlib, telega and what it needs), which is then built like any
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
    [ -d src/gleam/deps ] && exit 0
    echo "gleam-gen: src/gleam/ is missing, and this isn't a git checkout with gleam installed" >&2
    exit 1
fi

cd gleam
gleam deps download >/dev/null
rm -rf build/gen
mkdir -p build/gen

# The Gleam packages from the manifest, each after the ones it needs.
# rebar3 packages (telemetry) are rebar.config deps instead.
gleam_packages() {
    grep -o '{ name = "[a-z_0-9]*".*requirements = \[[^]]*\]' manifest.toml |
        sed -E 's/\{ name = "([a-z_0-9]*)".*build_tools = \[([^]]*)\].*requirements = \[(.*)\]/\1 \2 \3/' |
        while read -r name tools reqs; do
            case "$tools" in *'"gleam"'*) ;; *) continue ;; esac
            echo "$name $name"
            for r in $(echo "$reqs" | tr -d '",'); do echo "$r $name"; done
        done | tsort | while read -r name; do
            grep -q "{ name = \"$name\".*build_tools = \[\"gleam\"" manifest.toml && echo "$name"
        done
}

PACKAGES=$(gleam_packages)
for pkg in $PACKAGES; do
    gleam compile-package --target erlang --no-beam --no-dev \
        --package "build/packages/$pkg" --out "build/gen/$pkg" --lib build/gen
done
gleam compile-package --target erlang --no-beam --no-dev \
    --package . --out build/gen/inky --lib build/gen
cd ..

# Each package in src/gleam/deps/<name>/; --exclude '*' keeps --delete away
# from anything but .erl files.
mkdir -p src/gleam/deps
for pkg in $PACKAGES; do
    mkdir -p "src/gleam/deps/$pkg"
    rsync -rc --delete --include '*.erl' --exclude '*' \
        "gleam/build/gen/$pkg/_gleam_artefacts/" "src/gleam/deps/$pkg/"
done
# A package no longer in the manifest.
for dir in src/gleam/deps/*/; do
    pkg=$(basename "$dir")
    case " $(echo $PACKAGES) " in *" $pkg "*) ;; *) rm -rf "$dir" ;; esac
done
rsync -rc --delete --include '*.erl' --exclude '*' \
    gleam/build/gen/inky/_gleam_artefacts/ src/gleam/
