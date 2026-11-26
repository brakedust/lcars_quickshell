# S13 — Nested KWin dev loop (and our own notification server)

**Question:** In the normal Plasma session, plasmashell owns
`org.freedesktop.Notifications`, so our `NotificationServer` can't register
there. Can we develop inside a **nested KWin** with its **own D-Bus session**
instead — no logout, no stopping plasmashell?

## How we tested

`session.sh` runs *inside* the nested compositor (`--exit-with-session`):
starts `qs -p shell`, checks who owns `org.freedesktop.Notifications`,
sends a notification, waits. `shell/shell.qml` is a `NotificationServer`
plus an LCARS-style popup `PanelWindow` (layer `Overlay`) per screen.

```sh
timeout 30 dbus-run-session -- kwin_wayland --no-lockscreen \
  --width 1280 --height 720 --socket wayland-lcars-s13 \
  --exit-with-session "$PWD/session.sh"
```

## Results

- ✅ **Nested KWin works** as a 1280×720 window on the desktop ("KDE
  Wayland Compositor WL-0"); Quickshell inside sees one screen
  `WL-0 1280x720 @1`.
- ✅ **Separate bus:** `dbus-run-session` gives the nested session its own
  session bus, so nothing collides with the host's plasmashell. KWin even
  auto-activates its own portals on it.
- ✅ **We own `org.freedesktop.Notifications`** there (`GetNameOwner` →
  `:1.5` = our qs) and received
  `S13 Nested | Incoming transmission | … | urgency 1`.
- ✅ **Popup renders** inside the nested compositor
  (`nested-notification.png`).
- ⚠️ KWin 6 has **no `--windowed`** flag — nested mode is automatic when
  `WAYLAND_DISPLAY` points at a running compositor.
- ⚠️ Startup takes a few seconds; an early screenshot showed only black.
- ℹ️ `notify-send` delivered the notification but printed "A connection to
  the bus can't be made" (likely a portal/app-ID side effect); a raw
  `gdbus call … org.freedesktop.Notifications.Notify` is quieter.
- ℹ️ Harmless warnings: portal app-ID registration, and "Wayland connection
  broke" when the nested KWin exits at the end.
- 🎁 **Bonus:** `kwin_wayland --output-count N`, `--scale S`,
  `--width/--height` → test multi-monitor, HiDPI/4K scaling and odd aspect
  ratios without extra hardware.

## Decision

Dev loop for anything that needs session-exclusive D-Bus names
(notifications, later possibly OSD/tray) = **nested KWin + `dbus-run-session`**,
wrapped in a `dev-nested.sh` helper (size/outputs/scale flags). Everyday
visual work stays in the host session with `qs -c lcars`.
