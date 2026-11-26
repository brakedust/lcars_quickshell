#!/bin/sh
# S5 helper: proves the shortcut ran (journal line + marker file) and shows a notification.
echo "S5 fired at $(date +%T)"
date +%T > "$HOME/.cache/lcars-s5-fired"
notify-send "S5" "X-KDE-Shortcuts fired"
