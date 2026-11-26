#!/usr/bin/env bash
# Phase 0, S1–S4 — install the throwaway "LCARS Spike" session.
#
# What this installs (all removed again by teardown.sh):
#   1. A session entry in /usr/local/share/wayland-sessions (needs sudo)  -> S1
#   2. A user drop-in that stops plasmashell, but only in that session    -> S2, S3
#   3. A user service that runs the hello bar, only in that session       -> S4
#
# Usage: ./setup.sh [--dry-run] [--usr-share]
#   --dry-run    print every step and command without changing anything
#   --usr-share  install the session file in /usr/share/wayland-sessions
#                (fallback if the login screen ignores /usr/local/share)
set -euo pipefail

SPIKE_DIR="$(cd "$(dirname "$0")" && pwd)"
DRY=0
SESSION_DIR=/usr/local/share/wayland-sessions
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --usr-share) SESSION_DIR=/usr/share/wayland-sessions ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

SESSION_FILE="$SESSION_DIR/lcars-spike.desktop"
# sudo -A needs an askpass helper (SUDO_ASKPASS); in a normal terminal plain sudo prompts.
if [ -n "${SUDO_ASKPASS:-}" ]; then SUDO=(sudo -A); else SUDO=(sudo); fi
UNIT_DIR="$HOME/.config/systemd/user"
DROPIN="$UNIT_DIR/plasma-plasmashell.service.d/lcars-spike.conf"
SERVICE="$UNIT_DIR/lcars-spike.service"
TOTAL=6
N=0

# ---- output helpers -------------------------------------------------------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_H=$'\e[38;2;255;151;123m'; C_W=$'\e[38;2;55;166;209m'; C_D=$'\e[38;2;158;165;186m'; C_R=$'\e[0m'
else C_H=; C_W=; C_D=; C_R=; fi
step()   { N=$((N + 1)); printf '\n%s[%d/%d] %s%s\n' "$C_H" "$N" "$TOTAL" "$1" "$C_R"; }
why()    { printf '      %swhy:%s %s\n' "$C_W" "$C_R" "$1"; }
note()   { printf '      %s%s%s\n' "$C_D" "$1" "$C_R"; }
result() { printf '      result: %s\n' "$1"; }
run() {
  # Print the exact command, then run it (or just print it in --dry-run).
  if [ "$DRY" = 1 ]; then printf '      WOULD RUN: %s\n' "$*"; else printf '      run: %s\n' "$*"; "$@"; fi
}
# Write stdin to a file (optionally with sudo), showing the content first.
write_file() {
  local target="$1" use_sudo="${2:-}" content
  content="$(cat)"
  printf '%s\n' "$content" | sed 's/^/        | /'
  if [ "$DRY" = 1 ]; then printf '      WOULD WRITE: %s\n' "$target"; return; fi
  if [ -n "$use_sudo" ]; then
    printf '      run: %s install -D -m 644 /dev/stdin %s\n' "${SUDO[*]}" "$target"
    printf '%s\n' "$content" | "${SUDO[@]}" install -D -m 644 /dev/stdin "$target"
  else
    printf '      run: install -D -m 644 /dev/stdin %s\n' "$target"
    printf '%s\n' "$content" | install -D -m 644 /dev/stdin "$target"
  fi
}

[ "$DRY" = 1 ] && printf '%sDRY RUN — nothing will be changed.%s\n' "$C_W" "$C_R"

# ---- 1 --------------------------------------------------------------------
step "Preflight checks"
why "the session reuses Plasma's own start command, and the hello bar needs Quickshell"
PLASMA_EXEC="$(grep -m1 '^Exec=' /usr/share/wayland-sessions/plasma.desktop | cut -d= -f2-)"
PLASMA_TRYEXEC="$(grep -m1 '^TryExec=' /usr/share/wayland-sessions/plasma.desktop | cut -d= -f2-)"
note "plasma.desktop Exec    = $PLASMA_EXEC"
note "plasma.desktop TryExec = $PLASMA_TRYEXEC"
command -v qs >/dev/null || { result "FAIL — qs (quickshell) not found"; exit 1; }
note "qs = $(command -v qs) ($(qs --version | head -1))"
note "session file will be   = $SESSION_FILE"
note "DESKTOP_SESSION in that session should therefore be exactly that path"
result "OK"

# ---- 2 --------------------------------------------------------------------
step "Install the session entry (S1)"
why "the login screen lists every *.desktop file in its wayland-sessions directories;"
note "same Exec/TryExec as Plasma, DesktopNames=KDE so apps still see a KDE desktop"
if [ -e "$SESSION_FILE" ]; then note "exists already → will be overwritten"; fi
write_file "$SESSION_FILE" sudo <<EOF
[Desktop Entry]
Type=Application
Exec=$PLASMA_EXEC
TryExec=$PLASMA_TRYEXEC
DesktopNames=KDE
Name=LCARS Spike
Comment=Phase 0 S1–S4 throwaway session (Plasma without plasmashell + hello bar)
EOF
result "CHANGED"

# ---- 3 --------------------------------------------------------------------
step "Install the plasmashell drop-in (S2/S3)"
why "systemd skips plasmashell when DESKTOP_SESSION is the spike session; Plasma itself is untouched"
note "'!' negates the condition; a failed Condition* means 'skipped', not 'failed'"
write_file "$DROPIN" <<EOF
# Installed by spikes/01-04-session/setup.sh — removed by teardown.sh
[Unit]
ConditionEnvironment=!DESKTOP_SESSION=$SESSION_FILE
EOF
result "CHANGED"

# ---- 4 --------------------------------------------------------------------
step "Install the hello-bar user service (S4)"
why "runs our Quickshell bar in the slot plasmashell normally occupies, only in the spike session"
note "ordering copied from plasma-plasmashell.service: After=plasma-ksmserver.service, WantedBy=plasma-core.target"
write_file "$SERVICE" <<EOF
# Installed by spikes/01-04-session/setup.sh — removed by teardown.sh
[Unit]
Description=LCARS spike hello bar (Phase 0 S1–S4)
PartOf=graphical-session.target
After=plasma-ksmserver.service
ConditionEnvironment=DESKTOP_SESSION=$SESSION_FILE

[Service]
ExecStart=$(command -v qs) -p $SPIKE_DIR/shell
Environment=LCARS_SPIKE_DIR=$SPIKE_DIR
Restart=on-failure
RestartSec=2

[Install]
WantedBy=plasma-core.target
EOF
result "CHANGED"

# ---- 5 --------------------------------------------------------------------
step "Reload systemd and enable the service"
why "systemd only sees new/changed unit files after daemon-reload; enable adds the WantedBy link"
run systemctl --user daemon-reload
run systemctl --user enable lcars-spike.service
if [ "$DRY" = 0 ]; then
  note "plasmashell condition now: $(systemctl --user cat plasma-plasmashell.service | grep '^ConditionEnvironment' || echo none)"
  note "lcars-spike enabled: $(systemctl --user is-enabled lcars-spike.service)"
fi
note "nothing starts now: in this (Plasma) session the service's condition is false"
result "CHANGED"

# ---- 6 --------------------------------------------------------------------
step "Next steps"
note "1. Baseline (if not done yet):   $SPIKE_DIR/check.sh"
note "2. Log out. At the login screen: is \"LCARS Spike\" listed? (S1)"
note "     not listed → log into Plasma, run ./teardown.sh, then ./setup.sh --usr-share"
note "3. Log into LCARS Spike: expect no Plasma panel, only the hello bar."
note "     press RUN CHECKS (or Ctrl+Alt+T → $SPIKE_DIR/check.sh)"
note "4. Press LOG OUT, log back in choosing **Plasma** (the login screen may preselect LCARS Spike)."
note "5. Run check.sh once more, then ./teardown.sh"
note "Escape hatches: Ctrl+Alt+T = Konsole · Ctrl+Alt+F3 = text console · teardown.sh removes everything"
result "OK"
