#!/bin/sh
# Every check of the ports, from the bottom of the pyramid up:
#
#   ports/aether/tests/run.sh              all of them
#   ports/aether/tests/run.sh translator   the written ports are up to date
#   ports/aether/tests/run.sh oracle       the ports do what Schevana does
#   ports/aether/tests/run.sh unit         the parts written by hand
#   ports/aether/tests/run.sh desktop      the program, driven on a screen
#
# It needs scheme (and SDL3, for Schevana's core) and ae on the path, and
# xvfb-run where there is no display. What it makes goes to
# ports/aether/build.

cd "$(dirname "$0")/../../.." || exit 2
here=ports/aether
out=$here/build
libs="--lib $here/lib --lib vendor/aether-ui"
scenarios="prism glass frames bars controls menus boards cards tables edit
           popups charts hues rings boids3d rules springies boids life fireflies clock palettes complete"
port=${AETHER_UI_TEST_PORT:-9731}
failed=0
mkdir -p $out

fail() { echo "FAILED: $1"; failed=1; }

# Runs "$0 --one $1 <name>" for each name after $1, four at once.
each() {
  what=$1; shift
  printf '%s\n' "$@" | xargs -P 4 -I{} "$here/tests/run.sh" --one "$what" {}
}

translator() {
  scheme --script tools/aether.ss --check || fail translator
}

oracle() {
  ae build $here/tests/trace.ae $libs --units=auto -o $out/trace >$out/trace.log 2>&1 ||
    { cat $out/trace.log; fail "building trace"; return; }
  each oracle $scenarios || fail oracle
}

unit() {
  each unit $here/tests/unit/spec_*.ae || fail unit
}

desktop() {
  ae build $here/schevana.ae $libs -DAETHER_UI_WITH_DRIVER --units=auto -o $out/driven \
    >$out/driven.log 2>&1 ||
    { cat $out/driven.log; fail "building schevana"; return; }
  # each drives a desktop of its own
  each desktop windows:$port apps:$((port + 1)) || fail desktop
}

# One name of `each`: these run side by side, so each says one thing.
if [ "$1" = --one ]; then
  case $2 in
    oracle)
      # a time is written as the clock here has it
      TZ=UTC scheme --script $here/tests/oracle.ss "$3" >$out/$3.schevana 2>&1
      $out/trace "$3" >$out/$3.port 2>&1
      scheme --script $here/tests/compare.ss "$3" $out/$3.schevana \
        $out/$3.port ;;
    unit)
      log=$out/$(basename "$3" .ae).log
      ae run "$3" $libs >"$log" 2>&1
      ended=$?
      echo "$(basename "$3" .ae): $(grep -E 'passing|failing' "$log" |
        tr -s ' \n' ' ')"
      [ $ended = 0 ] || { grep -A3 '✗\|^error' "$log"; exit 1; } ;;
    desktop)
      name=${3%:*}
      port=${3#*:}
      screen=
      [ -n "$DISPLAY$WAYLAND_DISPLAY" ] ||
        screen="xvfb-run -a -s '-screen 0 1600x1000x24'"
      rm -f $out/look_$name $out/look_$name.prev   # what a run before kept
      # the program's own process, not the screen's, is the one to end
      eval "$screen sh -c 'echo \$\$ >$out/pid_$name; exec \"\$@\"' sh \
        env AETHER_UI_TEST_PORT=$port SCHEVANA_LOOK=$out/look_$name \
        $out/driven Clock REPL" >$out/desktop_$name.log 2>&1 &
      log=$out/spec_$name.log
      AETHER_UI_TEST_PORT=$port ae run $here/tests/spec_$name.ae \
        --lib vendor/aether-ui/tests/lib --lib $here/tests/lib >"$log" 2>&1
      ended=$?
      echo "$name: $(grep -E 'passing|failing' "$log" | tr -s ' \n' ' ')"
      kill "$(cat $out/pid_$name)"
      wait
      [ $ended = 0 ] || { grep -A3 '✗\|FAIL\|^error' "$log"; exit 1; } ;;
  esac
  exit
fi

for part in ${@:-translator oracle unit desktop}; do
  echo "--- $part"
  case $part in
    translator|oracle|unit|desktop) $part ;;
    *) echo "no part $part"; exit 2 ;;
  esac
done
exit $failed
