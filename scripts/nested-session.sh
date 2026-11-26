#!/usr/bin/env bash
# Runs inside the nested KWin started by dev-nested.sh. When this script exits,
# the nested KWin exits too (--exit-with-session).
set -u
echo "nested: WAYLAND_DISPLAY=$WAYLAND_DISPLAY"
[ "${LCARS_NESTED_KONSOLE:-0}" = 1 ] && konsole >/dev/null 2>&1 &
# Run from the repo path (not the lcars symlink) so the nested instance is
# independent of the installed config and of any host `qs -c lcars` instance.
exec qs -p "$LCARS_REPO/shell"
