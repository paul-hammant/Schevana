#!/bin/sh
# Builds the desktop, with every app in it, as build/schevana.
#
#   ./build.sh            the program
#   ./build.sh --quick    the same sooner, for while it is worked on: it isn't
#                         optimized, so it runs slower
#   ./build.sh --driver   build/driven, which the desktop's specs and the
#                         screenshots drive over HTTP
#
# It needs Aether (ae) on the path, 0.1062.0 or later, and what aether-ui
# needs: GTK 4 on Linux, and nothing more on a Mac. tools/deps.sh fetches aether-ui and the rest, once.
cd "$(dirname "$0")" || exit 1
out=build/schevana
driver=
quick=
for arg; do
  case $arg in
    --driver) out=build/driven; driver=-DAETHER_UI_WITH_DRIVER ;;
    --quick) quick=--quick ;;
    *) echo "build.sh: no option $arg (there are --quick and --driver)" >&2; exit 2 ;;
  esac
done
tools/deps.sh || exit 1
mkdir -p build
ae build schevana.ae --lib . --lib lib --lib deps/ae3d/src --lib deps/aether-ui \
  --lib deps/ae2d $driver $quick \
  --units=auto --null-check --stack-check -o $out >$out.log 2>&1 || { cat $out.log; exit 1; }
echo $out
