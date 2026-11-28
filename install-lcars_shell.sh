#!/usr/bin/env bash
# Install the LCARS Quickshell session.
#
# Everything lives in your home directory except the login-screen session
# entry, which needs sudo. Safe to run repeatedly: unchanged pieces are skipped.
#
# Usage: ./install-lcars_shell.sh [--dry-run] [--quiet] [--verbose] [--yes]
#   --dry-run   narrate every step without changing anything
#   --quiet     only step headers and results
#   --verbose   also show the output of every command
#   --yes       answer yes to "install missing packages / font?" prompts
set -uo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "$0")/scripts/common.sh"

YES=0
for arg in "$@"; do
  parse_common_flag "$arg" && continue
  case "$arg" in
    --yes|-y) YES=1 ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done
ask() { [ "$YES" = 1 ] && [ "$DRY" = 0 ] && return 0; confirm "$1"; }

TOTAL=8
[ "$DRY" = 1 ] && printf '%sDRY RUN — nothing will be changed.%s\n' "$C_W" "$C_R"
printf 'Repo: %s\n' "$REPO_DIR"

# ---- 1 ------------------------------------------------------------------------
step "Check dependencies"
why "the shell needs Quickshell, the terminal widget + tmux (drop-down terminal), Plasma's task manager module, ImageMagick (wallpapers) and the Antonio font"
PACKAGES=(quickshell qmltermwidget tmux plasma-workspace ImageMagick)
missing=()
for p in "${PACKAGES[@]}"; do
  if rpm -q "$p" >/dev/null 2>&1; then note "ok       $p ($(rpm -q --qf '%{VERSION}' "$p"))"
  else note "MISSING  $p"; missing+=("$p"); fi
done
if [ ${#missing[@]} -gt 0 ]; then
  note "install with: ${SUDO[*]} dnf install ${missing[*]}"
  if ask "Install the missing packages now?"; then
    run "${SUDO[@]}" dnf install -y "${missing[@]}" || die "dnf install failed"
  elif [ "$DRY" = 1 ]; then printf '      WOULD ASK to run: %s dnf install -y %s\n' "${SUDO[*]}" "${missing[*]}"
  else die "missing packages: ${missing[*]}"; fi
fi
FONT_URL="https://github.com/google/fonts/raw/main/ofl/antonio/Antonio%5Bwght%5D.ttf"
FONT_FILE="$HOME/.local/share/fonts/Antonio-VariableFont_wght.ttf"
if [ -n "$(fc-list :family=Antonio)" ]; then note "ok       font Antonio"
else
  note "MISSING  font Antonio (Google Fonts, SIL Open Font License)"
  if ask "Download Antonio to $FONT_FILE?"; then
    run curl -fsSL -o "$FONT_FILE" --create-dirs "$FONT_URL" || die "font download failed"
    run fc-cache -f "$(dirname "$FONT_FILE")"
  elif [ "$DRY" = 1 ]; then printf '      WOULD ASK to download %s\n' "$FONT_URL"
  else note "continuing without it — text falls back to another font"; fi
fi
QS_BIN="$(command -v qs || true)"
[ -n "$QS_BIN" ] || [ "$DRY" = 1 ] || die "qs not found after dependency check"
QS_BIN="${QS_BIN:-/usr/bin/qs}"
result "OK"

# ---- 2 ------------------------------------------------------------------------
step "Link the Quickshell config"
why "'qs -c lcars' finds configs in ~/.config/quickshell/<name>; the symlink points it at this repo so edits apply live"
target="$REPO_DIR/shell"
if [ -L "$QS_CONFIG_LINK" ] && [ "$(readlink "$QS_CONFIG_LINK")" = "$target" ]; then
  note "symlink exists → $target"
  result "SKIP — already done"
elif [ -e "$QS_CONFIG_LINK" ] && [ ! -L "$QS_CONFIG_LINK" ]; then
  die "$QS_CONFIG_LINK exists and is not a symlink — move it away first"
else
  [ -L "$QS_CONFIG_LINK" ] && note "symlink exists → $(readlink "$QS_CONFIG_LINK") (will be repointed)"
  run mkdir -p "$(dirname "$QS_CONFIG_LINK")"
  run ln -sfn "$target" "$QS_CONFIG_LINK" || die "could not create symlink"
  result "CHANGED"
fi

# ---- 3 ------------------------------------------------------------------------
step "Create config and state directories"
why "config.json is yours to edit (the shell only reads it); state.json is written by the shell"
CONFIG_JSON="$LCARS_CONFIG_DIR/config.json"
run mkdir -p "$LCARS_CONFIG_DIR" "$LCARS_STATE_DIR" "$LCARS_CACHE_DIR"
if [ -e "$CONFIG_JSON" ]; then
  note "$CONFIG_JSON exists → left untouched"
  result "SKIP — already done"
else
  put_file "$CONFIG_JSON" <<'EOF'
{
  "uiScale": 1.0,
  "primaryScreen": "",
  "screens": {},
  "wallpaper": { "mode": "rotate", "intervalMin": 30, "fixed": "" },
  "autohide": { "mode": "rails", "animateWindows": true },
  "terminal": { "heightRatio": 0.5 },
  "panel": { "buttonRadius": 5 }
}
EOF
  result "CHANGED (starter config with defaults — see PLAN.md → Configuration file)"
fi

# ---- 4 ------------------------------------------------------------------------
step "Choose where the session entry goes"
why "the login screen reads /usr/local/share/wayland-sessions (admin-owned) — verified in spike S1"
SESSION_FILE="$(installed_session_file)"
if [ -n "$SESSION_FILE" ]; then note "already installed at $SESSION_FILE → keep that path"
else SESSION_FILE="${SESSION_DIRS[0]}/$SESSION_BASENAME"; note "will install at $SESSION_FILE"; fi
note "the login manager sets DESKTOP_SESSION to the session name (SDDM) or the full path (others); the systemd files below match both"
result "OK"

# ---- 5 ------------------------------------------------------------------------
step "Install the systemd user unit and the plasmashell drop-in"
why "in the LCARS session systemd skips plasmashell and starts 'qs -c lcars' in its place; other sessions are unaffected"
SESSION_ID="${SESSION_BASENAME%.desktop}"
# < <(…) instead of a pipe: put_file must run in this shell to set PUT_CHANGED.
put_file "$UNIT_FILE" < <(render "$REPO_DIR/session/lcars-shell.service" "SESSION_ID=$SESSION_ID" "SESSION_FILE=$SESSION_FILE" "QS=$QS_BIN"); c1=$PUT_CHANGED
put_file "$DROPIN_FILE" < <(render "$REPO_DIR/session/plasma-plasmashell-lcars.conf" "SESSION_ID=$SESSION_ID" "SESSION_FILE=$SESSION_FILE"); c2=$PUT_CHANGED
run systemctl --user daemon-reload || die "daemon-reload failed"
if [ "$DRY" = 0 ] && systemctl --user is-enabled lcars-shell.service >/dev/null 2>&1; then
  note "lcars-shell.service already enabled"
else
  run systemctl --user enable lcars-shell.service || die "enable failed"
  c1=1
fi
note "nothing starts now — the unit's condition is only true in the LCARS session"
[ "$c1$c2" = "00" ] && result "SKIP — already done" || result "CHANGED"

# ---- 6 ------------------------------------------------------------------------
step "Install global shortcut files"
why "hidden .desktop files with X-KDE-Shortcuts register keys with kglobalaccel (spike S5)"
note "templates live in session/; Exec runs 'qs ipc -c lcars call …', a no-op outside the LCARS session"
changed=0
for f in "${SHORTCUT_FILES[@]}"; do
  put_file "$APPS_DIR/$f" < <(render "$REPO_DIR/session/$f" "QS=$QS_BIN")
  [ "$PUT_CHANGED" = 1 ] && changed=1
done
if [ "$changed" = 1 ]; then
  note "kbuildsycoca6 rebuilds the app cache; kglobalaccel picks up X-KDE-Shortcuts from it"
  run kbuildsycoca6 || die "kbuildsycoca6 failed"
  result "CHANGED"
else
  result "SKIP — already done"
fi

# ---- 7 ------------------------------------------------------------------------
step "Pre-scale wallpapers"
why "the shell loads 4K-sized copies from the cache, not the up-to-7680 px repo images (~200 MB RAM each to decode)"
CACHE_WALL="$LCARS_CACHE_DIR/wallpapers"
before=$(ls "$CACHE_WALL"/*.jpg 2>/dev/null | wc -l)
if [ "$DRY" = 1 ]; then printf '      WOULD RUN: %s\n' "$REPO_DIR/wallpapers/prescale.sh --quiet"
else run "$REPO_DIR/wallpapers/prescale.sh" --quiet || die "prescale failed"; fi
note "$CACHE_WALL: $(ls "$CACHE_WALL"/*.jpg 2>/dev/null | wc -l) images (was $before); up-to-date copies are skipped"
result "OK"

# ---- 8 ------------------------------------------------------------------------
step "Install the login-screen session entry (sudo)"
why "adds \"LCARS\" to the session list at the login screen"
put_file "$SESSION_FILE" sudo < "$REPO_DIR/session/lcars.desktop" || die "could not install $SESSION_FILE"
[ "$PUT_CHANGED" = 1 ] && result "CHANGED" || result "SKIP — already done"

printf '\n%sDone.%s Next:\n' "$C_H" "$C_R"
printf '  • develop in this session:  qs -c lcars   (gallery: qs ipc -c lcars call gallery toggle)\n'
printf '  • nested test session:       ./dev-nested.sh\n'
printf '  • check the install:         ./status-lcars_shell.sh\n'
printf '  • real session:              log out, choose "LCARS" at the login screen\n'
printf '    escape hatches: Ctrl+Alt+T = Konsole · Ctrl+Alt+F3 = text console · ./remove-lcars_shell.sh\n'
