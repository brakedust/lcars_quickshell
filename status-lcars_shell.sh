#!/usr/bin/env bash
# Report the state of every piece of the LCARS Quickshell install. Read-only.
#
# Usage: ./status-lcars_shell.sh
set -uo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "$0")/scripts/common.sh"
[ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ] && { sed -n '2,4p' "$0"; exit 0; }

ok()   { printf '  %sok%s       %s\n' "$C_OK" "$C_R" "$1"; }
bad()  { printf '  %sMISSING%s  %s\n' "$C_BAD" "$C_R" "$1"; }
info() { printf '  %s·%s        %s\n' "$C_D" "$C_R" "$1"; }
head_() { printf '\n%s%s%s\n' "$C_H" "$1" "$C_R"; }

head_ "Dependencies"
for p in quickshell qmltermwidget tmux plasma-workspace ImageMagick; do
  if rpm -q "$p" >/dev/null 2>&1; then ok "$p $(rpm -q --qf '%{VERSION}' "$p")"; else bad "$p"; fi
done
if [ -n "$(fc-list :family=Antonio)" ]; then ok "font Antonio"; else bad "font Antonio"; fi

head_ "Quickshell config"
if [ -L "$QS_CONFIG_LINK" ]; then
  t="$(readlink "$QS_CONFIG_LINK")"
  if [ "$t" = "$REPO_DIR/shell" ]; then ok "$QS_CONFIG_LINK → $t"; else info "$QS_CONFIG_LINK → $t (not this repo)"; fi
else bad "$QS_CONFIG_LINK (symlink)"; fi
for f in "$LCARS_CONFIG_DIR/config.json" "$LCARS_STATE_DIR" "$LCARS_CACHE_DIR"; do
  if [ -e "$f" ]; then ok "$f"; else bad "$f"; fi
done

n=$(ls "$LCARS_CACHE_DIR/wallpapers"/*.jpg 2>/dev/null | wc -l)
if [ "$n" -gt 0 ]; then ok "$LCARS_CACHE_DIR/wallpapers ($n prescaled images)"; else bad "$LCARS_CACHE_DIR/wallpapers (run wallpapers/prescale.sh)"; fi
[ -e "$LCARS_STATE_DIR/state.json" ] && info "state: $(tr -d ' \n' < "$LCARS_STATE_DIR/state.json")"

head_ "Session entry"
SESSION_FILE="$(installed_session_file)"
if [ -n "$SESSION_FILE" ]; then ok "$SESSION_FILE"; else bad "lcars.desktop in ${SESSION_DIRS[*]}"; fi
info "this session: DESKTOP_SESSION=${DESKTOP_SESSION:-<unset>}"
if [ -n "$SESSION_FILE" ] && { [ "${DESKTOP_SESSION:-}" = "$SESSION_FILE" ] || [ "${DESKTOP_SESSION:-}" = "${SESSION_BASENAME%.desktop}" ]; }; then info "→ you are in the LCARS session"
else info "→ you are not in the LCARS session"; fi

head_ "systemd"
if [ -e "$UNIT_FILE" ]; then
  ok "$UNIT_FILE ($(systemctl --user is-enabled lcars-shell.service 2>/dev/null))"
  info "lcars-shell.service: $(systemctl --user show lcars-shell.service -p ActiveState --value) / condition $(systemctl --user show lcars-shell.service -p ConditionResult --value) / restarts $(systemctl --user show lcars-shell.service -p NRestarts --value)"
  grep -q "DESKTOP_SESSION=${SESSION_BASENAME%.desktop}$" "$UNIT_FILE" 2>/dev/null && grep -q "DESKTOP_SESSION=${SESSION_FILE:-none}$" "$UNIT_FILE" 2>/dev/null || info "unit condition does not match the installed session — rerun install"
else bad "$UNIT_FILE"; fi
if [ -e "$DROPIN_FILE" ]; then ok "$DROPIN_FILE"; else bad "$DROPIN_FILE"; fi
info "plasmashell: $(systemctl --user show plasma-plasmashell.service -p ActiveState --value) / condition $(systemctl --user show plasma-plasmashell.service -p ConditionResult --value)"

head_ "Shortcuts"
for f in "${SHORTCUT_FILES[@]}"; do
  if [ -e "$APPS_DIR/$f" ]; then ok "$APPS_DIR/$f"; else bad "$APPS_DIR/$f"; fi
done

head_ "Running instances"
qs list --all 2>&1 | sed 's/^/  /'
