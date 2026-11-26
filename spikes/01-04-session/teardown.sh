#!/usr/bin/env bash
# Phase 0, S1–S4 — remove everything setup.sh installed.
# Safe to run repeatedly; missing pieces are reported as SKIP.
#
# Usage: ./teardown.sh [--dry-run]
set -uo pipefail

DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1
UNIT_DIR="$HOME/.config/systemd/user"
DROPIN="$UNIT_DIR/plasma-plasmashell.service.d/lcars-spike.conf"
SERVICE="$UNIT_DIR/lcars-spike.service"
SESSION_FILES=(/usr/local/share/wayland-sessions/lcars-spike.desktop /usr/share/wayland-sessions/lcars-spike.desktop)
# sudo -A needs an askpass helper (SUDO_ASKPASS); in a normal terminal plain sudo prompts.
if [ -n "${SUDO_ASKPASS:-}" ]; then SUDO=(sudo -A); else SUDO=(sudo); fi
TOTAL=4
N=0

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_H=$'\e[38;2;255;151;123m'; C_W=$'\e[38;2;55;166;209m'; C_R=$'\e[0m'
else C_H=; C_W=; C_R=; fi
step()   { N=$((N + 1)); printf '\n%s[%d/%d] %s%s\n' "$C_H" "$N" "$TOTAL" "$1" "$C_R"; }
why()    { printf '      %swhy:%s %s\n' "$C_W" "$C_R" "$1"; }
result() { printf '      result: %s\n' "$1"; }
run() {
  if [ "$DRY" = 1 ]; then printf '      WOULD RUN: %s\n' "$*"; else printf '      run: %s\n' "$*"; "$@"; fi
}

[ "$DRY" = 1 ] && printf '%sDRY RUN — nothing will be changed.%s\n' "$C_W" "$C_R"

step "Disable and remove the hello-bar service"
why "removes the WantedBy=plasma-core.target link and the unit file"
if [ -e "$SERVICE" ]; then
  run systemctl --user disable lcars-spike.service
  run rm -f "$SERVICE"
  result "CHANGED"
else result "SKIP — $SERVICE not present"; fi

step "Remove the plasmashell drop-in"
why "plasmashell must start unconditionally again"
if [ -e "$DROPIN" ]; then
  run rm -f "$DROPIN"
  run rmdir --ignore-fail-on-non-empty "$(dirname "$DROPIN")"
  result "CHANGED"
else result "SKIP — $DROPIN not present"; fi

step "Reload systemd"
why "systemd must forget the removed unit and drop-in"
run systemctl --user daemon-reload
if [ "$DRY" = 0 ]; then
  printf '      plasmashell conditions now: %s\n' "$(systemctl --user cat plasma-plasmashell.service | grep '^ConditionEnvironment' || echo none)"
fi
result "OK"

step "Remove the session entry (sudo)"
why "takes \"LCARS Spike\" off the login screen"
removed=0
for f in "${SESSION_FILES[@]}"; do
  if [ -e "$f" ]; then run "${SUDO[@]}" rm -f "$f"; removed=1; fi
done
[ "$removed" = 1 ] && result "CHANGED" || result "SKIP — no lcars-spike.desktop found"

printf '\nDone. results-*.txt files are kept as the spike record.\n'
