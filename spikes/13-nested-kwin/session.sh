#!/bin/sh
# S13: runs *inside* the nested KWin (via --exit-with-session). When it exits, KWin exits.
D=$(dirname "$(readlink -f "$0")")
echo "nested WAYLAND_DISPLAY=$WAYLAND_DISPLAY DBUS=$DBUS_SESSION_BUS_ADDRESS"
qs -p "$D/shell" --no-color > /tmp/lcars-s13-qs.txt 2>&1 &
sleep 3
gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
  --method org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications
gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
  --method org.freedesktop.Notifications.GetServerInformation
gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
  --method org.freedesktop.Notifications.Notify "S13 Nested" 0 "" "Incoming transmission" \
  "Notification served by Quickshell inside a nested KWin session" "[]" "{}" 5000
sleep 12
