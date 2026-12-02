# Shared helpers for install-/remove-/status-lcars_shell.sh.
# Narrated output (PLAN.md → Scripts → Descriptive output): every step prints a
# numbered header, why it is needed, the exact commands, and a result.
# shellcheck shell=bash

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ---- install locations -------------------------------------------------------
CONFIG_NAME=lcars
QS_CONFIG_LINK="$HOME/.config/quickshell/$CONFIG_NAME"
UNIT_DIR="$HOME/.config/systemd/user"
UNIT_FILE="$UNIT_DIR/lcars-shell.service"
DROPIN_FILE="$UNIT_DIR/plasma-plasmashell.service.d/lcars.conf"
APPS_DIR="$HOME/.local/share/applications"
LCARS_CONFIG_DIR="$HOME/.config/lcars"
LCARS_STATE_DIR="$HOME/.local/state/lcars"
LCARS_CACHE_DIR="$HOME/.cache/lcars"
SESSION_DIRS=(/usr/local/share/wayland-sessions /usr/share/wayland-sessions)
SESSION_BASENAME=lcars.desktop
# Hidden .desktop files carrying X-KDE-Shortcuts (launcher Phase 6, terminal Phase 6).
SHORTCUT_FILES=(lcars-launcher.desktop lcars-switcher.desktop lcars-frame.desktop lcars-topbar.desktop lcars-bottom.desktop lcars-config.desktop)

# ---- options ---------------------------------------------------------------
DRY=0; QUIET=0; VERBOSE=0
N=0; TOTAL=0

# sudo -A needs an askpass helper (SUDO_ASKPASS); in a normal terminal plain sudo prompts.
if [ -n "${SUDO_ASKPASS:-}" ]; then SUDO=(sudo -A); else SUDO=(sudo); fi

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_H=$'\e[38;2;255;151;123m'; C_W=$'\e[38;2;55;166;209m'; C_D=$'\e[38;2;158;165;186m'
  C_OK=$'\e[38;2;55;166;209m'; C_BAD=$'\e[38;2;231;68;42m'; C_R=$'\e[0m'
else C_H=; C_W=; C_D=; C_OK=; C_BAD=; C_R=; fi

step()  { N=$((N + 1)); printf '\n%s[%d/%d] %s%s\n' "$C_H" "$N" "$TOTAL" "$1" "$C_R"; }
why()   { [ "$QUIET" = 1 ] || printf '      %swhy:%s %s\n' "$C_W" "$C_R" "$1"; }
note()  { [ "$QUIET" = 1 ] || printf '      %s%s%s\n' "$C_D" "$1" "$C_R"; }
result() {
  local color=$C_OK
  case "$1" in FAIL*|MISSING*) color=$C_BAD ;; esac
  printf '      result: %s%s%s\n' "$color" "$1" "$C_R"
}
die() { result "FAIL — $1"; exit 1; }

# Run a command, showing it first. Output is shown with --verbose, or on failure.
run() {
  if [ "$DRY" = 1 ]; then printf '      WOULD RUN: %s\n' "$*"; return 0; fi
  [ "$QUIET" = 1 ] || printf '      run: %s\n' "$*"
  local out rc
  out="$("$@" 2>&1)"; rc=$?
  if [ -n "$out" ] && { [ "$VERBOSE" = 1 ] || [ $rc -ne 0 ]; }; then printf '%s\n' "$out" | sed 's/^/        | /'; fi
  return $rc
}

# Render a template from session/ replacing @KEY@ placeholders: render <file> KEY=value...
render() {
  local file="$1"; shift
  local content; content="$(cat "$file")"
  local kv
  for kv in "$@"; do content="${content//@${kv%%=*}@/${kv#*=}}"; done
  printf '%s\n' "$content"
}

# Install content from stdin to a path; SKIP if identical. Usage: put_file <path> [sudo]
# Sets PUT_CHANGED=1 when the file was (or would be) written.
put_file() {
  local target="$1" use_sudo="${2:-}" content
  content="$(cat)"
  PUT_CHANGED=0
  if [ -f "$target" ] && [ "$(cat "$target")" = "$content" ]; then
    note "$target is already up to date"
    return 0
  fi
  PUT_CHANGED=1
  [ -e "$target" ] && note "$target exists but differs → will be replaced"
  if [ "$VERBOSE" = 1 ] || [ "$DRY" = 1 ]; then printf '%s\n' "$content" | sed 's/^/        | /'; fi
  if [ "$DRY" = 1 ]; then printf '      WOULD WRITE: %s\n' "$target"; return 0; fi
  if [ -n "$use_sudo" ]; then
    [ "$QUIET" = 1 ] || printf '      run: %s install -D -m 644 /dev/stdin %s\n' "${SUDO[*]}" "$target"
    printf '%s\n' "$content" | "${SUDO[@]}" install -D -m 644 /dev/stdin "$target"
  else
    [ "$QUIET" = 1 ] || printf '      run: install -D -m 644 /dev/stdin %s\n' "$target"
    printf '%s\n' "$content" | install -D -m 644 /dev/stdin "$target"
  fi
}

# Ask a yes/no question (default no). Non-interactive or --dry-run → no.
confirm() {
  [ "$DRY" = 1 ] && return 1
  [ -t 0 ] || return 1
  local answer
  read -r -p "      $1 [y/N] " answer
  [[ "$answer" =~ ^[Yy] ]]
}

# Where the session file is installed (first existing), or empty.
installed_session_file() {
  local d
  for d in "${SESSION_DIRS[@]}"; do
    [ -e "$d/$SESSION_BASENAME" ] && { printf '%s\n' "$d/$SESSION_BASENAME"; return; }
  done
}

parse_common_flag() {
  case "$1" in
    --dry-run) DRY=1 ;;
    --quiet|-q) QUIET=1 ;;
    --verbose|-v) VERBOSE=1 ;;
    *) return 1 ;;
  esac
}
