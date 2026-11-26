#!/usr/bin/env bash
# Remove the LCARS Quickshell session installed by install-lcars_shell.sh.
#
# Keeps your config (~/.config/lcars), state and cache unless --purge is given.
# Never touches this repo or ./wallpapers. Safe to run repeatedly.
#
# Usage: ./remove-lcars_shell.sh [--dry-run] [--quiet] [--verbose] [--purge]
set -uo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "$0")/scripts/common.sh"

PURGE=0
for arg in "$@"; do
  parse_common_flag "$arg" && continue
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

TOTAL=6
[ "$DRY" = 1 ] && printf '%sDRY RUN — nothing will be changed.%s\n' "$C_W" "$C_R"

# ---- 1 ------------------------------------------------------------------------
step "Disable and remove the systemd user unit"
why "removes the WantedBy=plasma-core.target link so nothing starts the LCARS shell any more"
if [ -e "$UNIT_FILE" ]; then
  run systemctl --user disable lcars-shell.service
  run rm -f "$UNIT_FILE"
  result "CHANGED"
else result "SKIP — $UNIT_FILE not present"; fi

# ---- 2 ------------------------------------------------------------------------
step "Remove the plasmashell drop-in"
why "plasmashell must start unconditionally again"
if [ -e "$DROPIN_FILE" ]; then
  run rm -f "$DROPIN_FILE"
  run rmdir --ignore-fail-on-non-empty "$(dirname "$DROPIN_FILE")"
  result "CHANGED"
else result "SKIP — $DROPIN_FILE not present"; fi
run systemctl --user daemon-reload
[ "$DRY" = 1 ] || note "plasmashell conditions now: $(systemctl --user cat plasma-plasmashell.service 2>/dev/null | grep '^ConditionEnvironment' || echo none)"

# ---- 3 ------------------------------------------------------------------------
step "Remove global shortcut files"
why "kglobalaccel drops a shortcut when its .desktop file disappears and the cache is rebuilt (spike S5)"
removed=0
for f in "${SHORTCUT_FILES[@]}"; do
  if [ -e "$APPS_DIR/$f" ]; then run rm -f "$APPS_DIR/$f"; removed=1; fi
done
if [ "$removed" = 1 ]; then run kbuildsycoca6; result "CHANGED"; else result "SKIP — none installed"; fi

# ---- 4 ------------------------------------------------------------------------
step "Remove the Quickshell config link"
why "'qs -c lcars' should no longer find this repo"
if [ -L "$QS_CONFIG_LINK" ]; then
  note "symlink → $(readlink "$QS_CONFIG_LINK")"
  run rm -f "$QS_CONFIG_LINK"
  run rmdir --ignore-fail-on-non-empty "$(dirname "$QS_CONFIG_LINK")"
  result "CHANGED"
elif [ -e "$QS_CONFIG_LINK" ]; then result "SKIP — $QS_CONFIG_LINK is not a symlink (not ours, left alone)"
else result "SKIP — not present"; fi

# ---- 5 ------------------------------------------------------------------------
step "Remove the login-screen session entry (sudo)"
why "takes \"LCARS\" off the login screen"
removed=0
for d in "${SESSION_DIRS[@]}"; do
  if [ -e "$d/$SESSION_BASENAME" ]; then run "${SUDO[@]}" rm -f "$d/$SESSION_BASENAME"; removed=1; fi
done
[ "$removed" = 1 ] && result "CHANGED" || result "SKIP — not installed"

# ---- 6 ------------------------------------------------------------------------
step "User data (config, state, cache)"
if [ "$PURGE" = 1 ]; then
  why "--purge: remove everything the shell created in your home directory"
  run rm -rf "$LCARS_CONFIG_DIR" "$LCARS_STATE_DIR" "$LCARS_CACHE_DIR"
  result "CHANGED"
else
  why "kept so a reinstall picks up your settings; use --purge to delete"
  for d in "$LCARS_CONFIG_DIR" "$LCARS_STATE_DIR" "$LCARS_CACHE_DIR"; do [ -e "$d" ] && note "kept $d"; done
  result "SKIP — kept"
fi

if pgrep -u "$USER" -f "qs -c $CONFIG_NAME" >/dev/null 2>&1; then
  printf '\nNote: an lcars Quickshell instance is still running in this session (it keeps running until you close it or log out).\n'
fi
printf '\nDone.\n'
