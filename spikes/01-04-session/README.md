# S1–S4 — Session spike (needs a logout)

**Questions**

| # | Question |
|---|---|
| S1 | Does Plasma Login Manager list a session file from `/usr/local/share/wayland-sessions`? |
| S2 | Is `DESKTOP_SESSION` = the chosen session file's path in the systemd user manager, and does it switch back when we log into Plasma again? |
| S3 | Does a user drop-in with `ConditionEnvironment=!DESKTOP_SESSION=…` stop plasmashell **only** in our session? |
| S4 | Does a user unit `WantedBy=plasma-core.target`, `After=plasma-ksmserver.service` start our Quickshell bar with a working `WAYLAND_DISPLAY`? |
| bonus | What breaks/disappears without plasmashell (splash, notifications, tray watcher, OSD, …)? |

## Files

| File | Purpose |
|---|---|
| `setup.sh` | installs session entry (`sudo -A`), plasmashell drop-in, hello-bar unit; `--dry-run`, `--usr-share` |
| `check.sh` | read-only; writes `results-<session>-<HHMMSS>.txt` |
| `teardown.sh` | removes everything setup installed; `--dry-run` |
| `shell/shell.qml` | hello bar: shows `DESKTOP_SESSION`, buttons **RUN CHECKS**, **KONSOLE**, **LOG OUT** (`org.kde.Shutdown.logout`) |

## Procedure

1. ✅ Baseline in Plasma: `./check.sh` → `results-plasma-*.txt` (done 2026-11-26).
2. `./setup.sh` (review with `./setup.sh --dry-run` first).
3. Log out. **S1:** is "LCARS Spike" on the login screen?
   - No → log into Plasma, `./teardown.sh`, `./setup.sh --usr-share`, retry.
4. Log into **LCARS Spike**. Expect no Plasma panel/wallpaper, only the hello
   bar. Note how long the splash screen stays. Press **RUN CHECKS**.
5. **LOG OUT**, log in choosing **Plasma** (the login screen may preselect
   LCARS Spike).
6. `./check.sh` again (S2: variable switched back?), then `./teardown.sh`.

Escape hatches: `Ctrl+Alt+T` (Konsole), `Ctrl+Alt+F3` (text console →
`./teardown.sh` or `loginctl terminate-user $USER`).

## Baseline observations (Plasma session, 2026-11-26)

- `DESKTOP_SESSION=/usr/share/wayland-sessions/plasma.desktop` in this
  process, the systemd user manager **and** `ksmserver`'s environment.
- D-Bus: plasmashell owns `org.kde.plasmashell`,
  `org.freedesktop.Notifications`; `org.kde.StatusNotifierWatcher` owned;
  `org.kde.krunner` and `org.kde.KSplash` are *activatable* (start on use).
- The OSD is an object (`/org/kde/osdService`) on `org.kde.plasmashell`, not
  its own bus name.
- Even in normal Plasma the splash's D-Bus helper
  (`dbus-:1.2-org.kde.KSplash@1.service`) exited with failure exactly 60 s
  after start — a 60 s splash timeout exists.

## Results (2026-11-26)

Run: setup 10:45 → LCARS Spike login 10:49:29 → checks 10:50:06 →
Plasma login 10:50:35 → checks 10:52:39. Files:
`results-plasma-102914.txt` (baseline), `results-lcars-spike-105006.txt`,
`results-plasma-105239.txt` (after switching back).

| # | Result | Evidence |
|---|---|---|
| S1 | ✅ | "LCARS Spike" listed and started from `/usr/local/share/wayland-sessions/lcars-spike.desktop`; `loginctl`: `Desktop=KDE`, `Type=wayland` |
| S2 | ✅ | `DESKTOP_SESSION=/usr/local/share/wayland-sessions/lcars-spike.desktop` in the process, the systemd user manager **and** ksmserver; back to `…/plasma.desktop` after the next Plasma login (the user manager is restarted per login — new PID 41412 → 43190) |
| S3 | ✅ | spike: `plasma-plasmashell` `ConditionResult=no`, inactive, no process; Plasma afterwards: `ConditionResult=yes`, running |
| S4 | ✅ | `lcars-spike.service` active, `NRestarts=0`, started 10:49:30 together with `plasma-core.target`, env has `WAYLAND_DISPLAY=wayland-1`, `DISPLAY=:0`, `XDG_CURRENT_DESKTOP=KDE`; condition false (inactive) in Plasma afterwards |

### Without plasmashell (bonus)

- ⚠️ **Splash screen: 31 s** (10:49:29 → 10:50:00) vs **1–2 s** in Plasma.
  ksplash waits for the "desktop ready" stage that plasmashell normally
  reports, then gives up after ~30 s. **Fix for the real shell:** report the
  stage ourselves once the frame is up —
  `org.kde.KSplash /KSplash org.kde.KSplash.setStage "desktop"` (call only
  when `org.kde.KSplash` is already owned, so we don't activate it), or
  disable the splash for the LCARS session. → to verify in Phase 1.
- `org.kde.plasmashell` and its OSD object: **missing** (expected).
- `org.freedesktop.Notifications`: not owned, only "activatable" — but its
  activation file runs `plasma_waitforname org.freedesktop.Notifications`,
  i.e. it just waits for plasmashell; **nothing would serve notifications**
  until our `NotificationServer` exists (Phase 6).
- Still working: `org.kde.StatusNotifierWatcher` (tray registrations,
  owned by kded), kglobalaccel (Ctrl+Alt+T), KWin, ksmserver, polkit agent,
  logout via the hello bar.
- Only failed unit: `app-imsettings-start@autostart` — also fails in Plasma
  (unrelated).

## Decision

The session strategy works as designed: session file in
`/usr/local/share/wayland-sessions`, `DESKTOP_SESSION` as the switch,
plasmashell suppressed by a `ConditionEnvironment=!…` drop-in, our shell as a
unit `WantedBy=plasma-core.target` / `After=plasma-ksmserver.service`. No
`LCARS_SESSION` wrapper needed. Add a `setStage("desktop")` call (or splash
opt-out) to avoid the 30 s splash.

## Incident during prep (2026-11-26)

Introspecting `org.kde.Shutdown` with `gdbus introspect` (to look up the
`logout` method) **D-Bus-activated `plasma-shutdown`**, which then sat idle
holding the name. Plasma's Log Out button stopped working: the logout greeter
(`org.kde.LogoutPrompt`) started and quit with "org.kde.Shutdown D-Bus
service is already registered". Fixed with
`systemctl --user stop 'dbus-:1.2-org.kde.Shutdown@0.service'`.

Lesson: never introspect/call activatable KDE session services just to
explore them — read `/usr/share/dbus-1/services/*.service` and
`/usr/share/dbus-1/interfaces/` instead, or use
`busctl --user --auto-start=no …`. `busctl status` doesn't activate.
