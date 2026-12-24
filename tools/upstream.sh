#!/bin/sh
# Says where Schevana's own tree is, which the translator reads and the oracle
# runs. It is this repository's `upstream` branch, at the commit that the ports
# are of, checked out on the first run as a worktree in upstream/, which git
# ignores. SCHEVANA=/some/checkout uses another.
set -e
commit=f938a4bb780d6aa90f963e465abed074ed9c4f44
root=$(cd "$(dirname "$0")/.." && pwd)

if [ -n "$SCHEVANA" ]; then
  [ -f "$SCHEVANA/schevana/base.sls" ] ||
    { echo "SCHEVANA=$SCHEVANA holds no Schevana" >&2; exit 1; }
  (cd "$SCHEVANA" && pwd)
  exit
fi
if [ ! -f "$root/upstream/schevana/base.sls" ]; then
  # by its commit, whatever the branch is called there
  git -C "$root" cat-file -e "$commit^{commit}" 2>/dev/null ||
    git -C "$root" fetch -q origin "$commit" >&2 ||
    git -C "$root" fetch -q https://github.com/paveluv/Schevana "$commit" >&2
  git -C "$root" worktree prune
  git -C "$root" worktree add -q --detach "$root/upstream" "$commit" >&2
fi
echo "$root/upstream"
