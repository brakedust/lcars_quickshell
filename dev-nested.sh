#!/usr/bin/env bash
# Run the LCARS shell inside a nested KWin with its own D-Bus session bus
# (spike S13). Use it for anything that needs session-exclusive D-Bus names
# (notifications, …) or to try other screen sizes, scales and monitor counts.
#
# Usage: ./dev-nested.sh [--size WxH] [--outputs N] [--scale S] [--konsole] [--gallery]
#   --size 1280x720   size of each nested output (window)
#   --outputs 1       number of nested outputs (opens one window each)
#   --scale 1         output scale, e.g. 2 to simulate HiDPI/4K
#   --konsole         also start a Konsole inside, to have a normal window
#   --gallery         open the component gallery on start
#
# IPC to the nested instance needs its display, e.g.:
#   WAYLAND_DISPLAY=wayland-lcars-dev qs ipc -p "$PWD/shell" call frame setMode rails
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SIZE=1280x720; OUTPUTS=1; SCALE=1; KONSOLE=0; GALLERY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --size) SIZE="$2"; shift ;;
    --outputs) OUTPUTS="$2"; shift ;;
    --scale) SCALE="$2"; shift ;;
    --konsole) KONSOLE=1 ;;
    --gallery) GALLERY=1 ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

echo "nested KWin: $OUTPUTS × $SIZE @ scale $SCALE (own D-Bus session; close the window to quit)"
export LCARS_NESTED_KONSOLE=$KONSOLE LCARS_GALLERY=$GALLERY LCARS_REPO="$REPO_DIR"
# kwin_wayland picks nested mode itself because WAYLAND_DISPLAY points at the host compositor.
# --exit-with-session takes a program path, so the in-session steps live in a helper script.
exec dbus-run-session -- kwin_wayland --no-lockscreen \
  --width "${SIZE%x*}" --height "${SIZE#*x}" --output-count "$OUTPUTS" --scale "$SCALE" \
  --socket "wayland-lcars-dev" \
  --exit-with-session "$REPO_DIR/scripts/nested-session.sh"
