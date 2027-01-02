#!/bin/sh
# Every check of the ports, from the bottom of the pyramid up:
#
#   tests/run.sh              all of them
#   tests/run.sh translator   the written ports are up to date
#   tests/run.sh oracle       the ports do what Schevana does
#   tests/run.sh unit         the parts written by hand
#   tests/run.sh gpu          the paints on this machine's GPU, held to the CPU's
#   tests/run.sh desktop      the program, driven on a screen
#
# It needs scheme (and SDL3, for Schevana's core) and ae on the path, and
# xvfb-run and xdotool. What it makes goes to build.

cd "$(dirname "$0")/.." || exit 2
tools/deps.sh || exit 2
root=$PWD
out=build
libs="--lib . --lib lib --lib tests/lib --lib deps/ae3d/src --lib deps/aether-ui --lib deps/ae2d"
scenarios="prism glass frames bars controls menus boards cards tables edit
           popups charts hues rings boids3d rules springies boids life fireflies clock palettes complete lispm floats syntax
           files viewer schaeme"
port=${AETHER_UI_TEST_PORT:-9731}
failed=0
mkdir -p $out

fail() { echo "FAILED: $1"; failed=1; }

# Runs "$0 --one $1 <name>" for each name after $1, four at once.
each() {
  what=$1; shift
  printf '%s\n' "$@" | xargs -P 4 -I{} "tests/run.sh" --one "$what" {}
}

translator() {
  scheme --script tools/aether.ss --check || fail translator
}

oracle() {
  tools/upstream.sh >/dev/null || { fail "Schevana's own tree"; return; }
  ae build tests/trace.ae $libs --units=auto -o $out/trace >$out/trace.log 2>&1 ||
    { cat $out/trace.log; fail "building trace"; return; }
  each oracle $scenarios || fail oracle
}

unit() {
  each unit tests/unit/spec_*.ae || fail unit
  linked
}

# Schaeme as a library, in a program that is C.
linked() {
  { ae build lib/schaeme/c/scheme.ae --emit=lib --lib lib --export=scheme_open \
      --export=scheme_eval --null-check --stack-check -o $out/libscheme.so &&
    cc -Wall -Werror tests/linked.c -o $out/linked -L$out -lscheme \
      -Wl,-rpath,'$ORIGIN'; } >$out/linked.log 2>&1 ||
    { cat $out/linked.log; fail "building linked"; return; }
  echo "linked: $($out/linked)" | tee $out/linked.log
  grep -q 'passing$' $out/linked.log || fail linked
}

gpu() {
  ae build tests/gpu.ae $libs -o $out/gpu >$out/gpu.log 2>&1 ||
    { cat $out/gpu.log; fail "building gpu"; return; }
  screen=
  [ -n "$DISPLAY$WAYLAND_DISPLAY" ] ||
    screen="xvfb-run -a -s '-screen 0 400x300x24'"
  # each way in its turn, as the drivers here may be the processor's
  for way in vulkan opengl; do
    for paint in rings glass evening steer; do
      eval "$screen timeout 60 $out/gpu $paint $way" 2>/dev/null \
        >$out/gpu_$paint.$way &
    done
    wait
    # a machine with no GPU has nothing to hold: it says so, and that is no
    # failure
    for paint in rings glass evening steer; do
      said=$out/gpu_$paint.$way
      echo "$way, $paint: $(grep "pixels\|numbers" $said | tail -1)" \
        "$(tail -2 $said | tr '\n' ' ')"
      case $(tail -1 $said) in
        same|"no GPU") ;; *) fail "gpu $way $paint" ;; esac
    done
  done
}

desktop() {
  ./build.sh --driver >/dev/null || { fail "building schevana"; return; }
  # a desktop of apps that fail
  ae build tests/trouble.ae $libs --units=auto --null-check --stack-check -DAETHER_UI_WITH_DRIVER \
    -o $out/trouble >$out/trouble.log 2>&1 ||
    { cat $out/trouble.log; fail "building trouble"; return; }
  # each drives a desktop of its own
  each desktop windows:$port apps:$((port + 1)) host:$((port + 2)) \
    vulkan:$((port + 3)) trouble:$((port + 4)) pointer:$((port + 5)) \
    opengl:$((port + 6)) no_vulkan:$((port + 7)) \
    whole_screen:$((port + 8)) controls_alone:$((port + 9)) \
    names:$((port + 10)) || fail desktop
}

# One name of `each`: these run side by side, so each says one thing.
if [ "$1" = --one ]; then
  case $2 in
    oracle)
      # a time is written as the clock here has it
      (cd "$(tools/upstream.sh)" &&
        PORT=$root TZ=UTC scheme --script $root/tests/oracle.ss "$3") \
        >$out/$3.schevana 2>&1
      TZ=UTC $out/trace "$3" >$out/$3.port 2>&1
      scheme --script tests/compare.ss "$3" $out/$3.schevana \
        $out/$3.port ;;
    unit)
      log=$out/$(basename "$3" .ae).log
      ae run "$3" $libs --null-check --stack-check >"$log" 2>&1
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
      # (it moves the pointer, so never the one of whoever runs this)
      [ $name = pointer ] &&
        screen="env -u WAYLAND_DISPLAY GDK_BACKEND=x11 xvfb-run -a -s '-screen 0 1600x1000x24'"
      rm -f $out/screen_$name $out/look_$name $out/look_$name.prev   # what a run before kept
      rm -f $out/debug_$name.sock $out/pictures_$name/schevana-*.png
      mkdir -p $out/pictures_$name
      # the desktop with two apps; or one app alone, as a program of the host's
      runs=driven
      without=
      starts="Clock REPL"
      [ $name = host ] && starts="--app Tasks --size 1180x700"
      [ $name = controls_alone ] && starts='--app Boids\ 3D'
      # (nobody here grants a window the whole screen: what it asks for is told)
      [ $name = whole_screen ] &&
        starts="--app Clock --fullscreen" && without=AETHER_UI_HEADLESS=1
      [ $name = trouble ] && { runs=trouble; starts=; }
      [ $name = vulkan ] && starts="Boids\ 3D"
      [ $name = no_vulkan ] &&
        starts="Rings" && without=VK_DRIVER_FILES=/none
      [ $name = opengl ] && starts="--gpu opengl Boids\ 3D"
      # the program's own process, not the screen's, is the one to end
      eval "$screen sh -c 'echo \$\$ >$out/pid_$name; echo \$DISPLAY \$XAUTHORITY >$out/screen_$name; exec \"\$@\"' sh \
        env $without AETHER_UI_TEST_PORT=$port AETHER_UI_TEST_CLIPBOARD=1 SCHEVANA_LOOK=$out/look_$name \
        SCHEVANA_PICTURES=$out/pictures_$name \
        SCHEVANA_DEBUG_SOCK=$root/$out/debug_$name.sock SCHEVANA_DEBUG_LIMIT_MS=1200 \
        $out/$runs $starts" >$out/desktop_$name.log 2>&1 &
      log=$out/spec_$name.log
      SCHEVANA_DEBUG_SOCK=$root/$out/debug_$name.sock \
      AETHER_UI_TEST_PORT=$port ae run tests/spec_$name.ae \
        --lib deps/aether-ui/tests/lib --lib tests/lib >"$log" 2>&1
      ended=$?
      echo "$name: $(grep -E 'passing|failing' "$log" | tr -s ' \n' ' ')"
      kill "$(cat $out/pid_$name)"
      wait
      # what is drawn changed the size of something, which shows for a frame (a
      # GtkGizmo is a part of the scroll bar GTK gives a text, and its own doing)
      grep 'without a current allocation' $out/desktop_$name.log |
        grep -v GtkGizmo && ended=1
      [ $ended = 0 ] || { grep -A3 '✗\|FAIL\|^error' "$log"; exit 1; } ;;
  esac
  exit
fi

for part in ${@:-translator oracle unit gpu desktop}; do
  echo "--- $part"
  case $part in
    translator|oracle|unit|gpu|desktop) $part ;;
    *) echo "no part $part"; exit 2 ;;
  esac
done
exit $failed
