#!/usr/bin/env bash
# Phase 0, S1–S4 — collect facts about the current session into a results file.
# Run it in the normal Plasma session (baseline), in the LCARS Spike session,
# and once more after switching back to Plasma.
#
# Usage: ./check.sh            (writes results-<session>-<time>.txt next to this script)
set -uo pipefail

SPIKE_DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL="$(basename "${DESKTOP_SESSION:-unknown}" .desktop)"
OUT="$SPIKE_DIR/results-$LABEL-$(date +%H%M%S).txt"

section() { printf '\n===== %s =====\n' "$1"; }
cmd() { printf '$ %s\n' "$*"; "$@" 2>&1; printf '\n'; }

{
  section "When / where"
  date
  echo "label: $LABEL"

  section "S1 — session files on disk"
  cmd ls -la /usr/local/share/wayland-sessions/ /usr/share/wayland-sessions/
  cmd loginctl show-session "${XDG_SESSION_ID:-}" -p Desktop -p Type -p Service -p State

  section "S2 — DESKTOP_SESSION (this process, systemd user manager, ksmserver)"
  echo "this process: DESKTOP_SESSION=${DESKTOP_SESSION:-<unset>}"
  echo "this process: XDG_SESSION_DESKTOP=${XDG_SESSION_DESKTOP:-<unset>} XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-<unset>}"
  echo "this process: WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-<unset>}"
  echo
  cmd sh -c "systemctl --user show-environment | grep -E '^(DESKTOP_SESSION|XDG_SESSION_DESKTOP|XDG_CURRENT_DESKTOP|WAYLAND_DISPLAY)='"
  KSM=$(pgrep -u "$USER" -x ksmserver | head -1)
  if [ -n "$KSM" ]; then
    echo "ksmserver pid $KSM environment:"
    tr '\0' '\n' < "/proc/$KSM/environ" | grep -E '^(DESKTOP_SESSION|XDG_SESSION_DESKTOP)=' | sed 's/^/  /'
  fi

  section "S3 — plasmashell"
  cmd sh -c "systemctl --user cat plasma-plasmashell.service | grep -E '^#|^Condition'"
  cmd systemctl --user show plasma-plasmashell.service -p ActiveState -p SubState -p ConditionResult -p ConditionTimestamp
  cmd sh -c "pgrep -a -u $USER plasmashell || echo 'plasmashell not running'"

  section "S4 — lcars-spike.service"
  cmd systemctl --user show lcars-spike.service -p ActiveState -p SubState -p ConditionResult -p NRestarts -p ExecMainStartTimestamp -p MainPID
  PID=$(systemctl --user show lcars-spike.service -p MainPID --value)
  if [ -n "$PID" ] && [ "$PID" != 0 ]; then
    echo "lcars-spike pid $PID environment:"
    tr '\0' '\n' < "/proc/$PID/environ" | grep -E '^(WAYLAND_DISPLAY|DESKTOP_SESSION|XDG_CURRENT_DESKTOP|DISPLAY)=' | sed 's/^/  /'
    echo
  fi
  cmd systemd-analyze --user critical-chain lcars-spike.service
  cmd systemctl --user show plasma-core.target plasma-workspace.target -p Id -p ActiveEnterTimestamp
  cmd sh -c "journalctl --user -b -u lcars-spike.service --no-pager | tail -15"
  cmd qs list --all

  section "Bonus — what's missing without plasmashell"
  echo "D-Bus names (owned = present):"
  ACTIVATABLE=$(busctl --user list --activatable --no-legend 2>/dev/null | awk '{print $1}')
  for name in org.kde.plasmashell org.freedesktop.Notifications org.kde.StatusNotifierWatcher \
              org.kde.krunner org.kde.KSplash org.kde.kglobalaccel \
              org.kde.KWin org.kde.Shutdown org.kde.ksmserver org.kde.polkit-kde-authentication-agent-1; do
    if busctl --user status "$name" >/dev/null 2>&1; then state="owned      "
    elif grep -qx "$name" <<<"$ACTIVATABLE"; then state="activatable"   # starts on first use
    else state="MISSING    "; fi
    echo "  $state $name"
  done
  # Plasma's OSD (volume/brightness popups) is an object on org.kde.plasmashell, not its own name
  if busctl --user --auto-start=no introspect org.kde.plasmashell /org/kde/osdService >/dev/null 2>&1; then
    echo "  present     org.kde.plasmashell /org/kde/osdService (OSD)"
  else echo "  MISSING     org.kde.plasmashell /org/kde/osdService (OSD)"; fi
  echo
  cmd sh -c "pgrep -a -u $USER ksplashqml || echo 'ksplashqml not running'"
  cmd sh -c "systemctl --user show plasma-ksplash.service -p ActiveState -p ExecMainStartTimestamp -p ExecMainExitTimestamp"
  cmd sh -c "journalctl --user -b --no-pager | grep -iE 'ksplash|splash' | tail -10"
  cmd sh -c "systemctl --user --failed --no-pager --no-legend"
} > "$OUT"

echo "wrote $OUT"
