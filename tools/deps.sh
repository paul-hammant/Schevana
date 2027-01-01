#!/bin/sh
# Fetches what the port is built with besides Aether into deps/, each at the
# commit named here, by git alone. Nothing is asked of the network for one that
# is there already. build.sh and tests/run.sh begin with it.
#
# To move to another commit, change it here and run this again: git won't
# overwrite a change made in deps/, and says so.
#
# (Aether's own `ae add` could since 0.1047.0. It keeps one version of each for
# all that is built on a machine, and ae3d whole, which is seven times as much.)
set -e
cd "$(dirname "$0")/.."

# get FOLDER COMMIT [the parts wanted, where the whole is large]
get() {
  dir=deps/$1 at=$2
  shift 2
  [ "$(git -C "$dir" rev-parse -q --verify HEAD 2>/dev/null)" = "$at" ] &&
    [ -f "$dir/.git/complete" ] && return
  echo "$dir at $at" >&2
  [ -d "$dir/.git" ] || git init -q "$dir"
  rm -f "$dir/.git/complete"
  git -C "$dir" config remote.origin.url \
    "https://github.com/aether-lang-dev/${dir#deps/}"
  # (without this git asks for each file that it turns out to lack by itself)
  git -C "$dir" config remote.origin.promisor true
  git -C "$dir" config remote.origin.partialclonefilter blob:none
  [ $# = 0 ] || git -C "$dir" sparse-checkout set "$@"
  git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$at"
  git -C "$dir" -c advice.detachedHead=false checkout -q "$at"
  touch "$dir/.git/complete"
}

get aether-ui ab90b1a87c234a2356482c563be154440930dc2e
get ae2d b4a3c05c4affc985f0cfea715c2e569334c7afbc # the commit of aether-ui's submodule
get ae3d 87dcf59d7f816dafc765a534ac7631695d4dcda2 src native
