#!/bin/sh
# Says which folder has the ae to build with: one whose compiler has each loop
# say now and then that it goes on, which is where sch_guard stops one that
# never ends. `ae build` has no option for that, and the compiler under it does
# (--preempt), so build/aether is the installed Aether with that passed on.
#
#   PATH="$(tools/loops.sh):$PATH"
#
# Where Aether isn't laid out as its installer does it, it is the installed one,
# and a loop that never ends holds up the desktop.
cd "$(dirname "$0")/.." || exit 1
ae=$(command -v ae) || { echo "Aether's ae isn't on the path" >&2; exit 1; }
ae=$(readlink -f "$ae")
from=$(dirname "$ae")
here=$PWD/build/aether
[ "$from" = "$here/bin" ] && { echo "$from"; exit; }
if [ ! -x "$from/aetherc" ] || [ ! -d "$from/../lib/aether" ] ||
  [ ! -d "$from/../share/aether" ]; then
  echo "no aetherc beside $ae: endless loops won't be stopped" >&2
  echo "$from"
  exit
fi
if [ ! -x "$here/bin/ae" ] || ! cmp -s "$ae" "$here/bin/ae"; then
  rm -rf "$here"
  mkdir -p "$here/bin" "$here/lib" "$here/share"
  ln -s "$(readlink -f "$from/../lib/aether")" "$here/lib/aether"
  ln -s "$(readlink -f "$from/../share/aether")" "$here/share/aether"
  printf '#!/bin/sh\nexec "%s" --preempt "$@"\n' "$from/aetherc" >"$here/bin/aetherc"
  chmod +x "$here/bin/aetherc"
  cp "$ae" "$here/bin/ae"
fi
echo "$here/bin"
