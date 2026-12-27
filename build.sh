#!/bin/sh
# Builds the desktop, with every app in it, as build/schevana.
#
#   ./build.sh            the program
#   ./build.sh --driver   build/driven, which the desktop's specs and the
#                         screenshots drive over HTTP
#
# It needs Aether (ae) on the path, 0.1039.0 or later, and what aether-ui
# needs: GTK 4 on Linux.
cd "$(dirname "$0")" || exit 1
out=build/schevana
driver=
[ "$1" = --driver ] && { out=build/driven; driver=-DAETHER_UI_WITH_DRIVER; }
mkdir -p build
command -v ae >/dev/null || { echo "Aether's ae isn't on the path" >&2; exit 1; }
ae build schevana.ae --lib . --lib lib --lib vendor/ae3d/src --lib vendor/aether-ui \
  --lib vendor/ae2d $driver \
  --units=auto -o $out >$out.log 2>&1 || { cat $out.log; exit 1; }
echo $out
