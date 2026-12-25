#!/bin/sh
# window-demo.sh: the checklist of Schevana's window-demo.ss, an app built with
# the widget kit, as a program of the host's desktop: its window is the host's,
# in Adwaita's look, with no Schevana desktop around it.
#
#   ./window-demo.sh [--style NAME]
dir=$(dirname "$0")
[ -x "$dir/build/schevana" ] || "$dir/build.sh" >/dev/null || exit 1
exec "$dir/build/schevana" --app Checklist "$@"
