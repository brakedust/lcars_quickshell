# S5 — `X-KDE-Shortcuts` in a user `.desktop` file

**Question:** Does a hidden `.desktop` file in `~/.local/share/applications`
with `X-KDE-Shortcuts=…` become a working global shortcut without visiting
System Settings?

## How we tested

1. `lcars-spike-shortcut.desktop` (`NoDisplay=true`,
   `X-KDE-Shortcuts=Meta+Ctrl+F11`) copied to `~/.local/share/applications/`.
2. `kbuildsycoca6` to rebuild KDE's service cache.
3. Asked kglobalaccel over D-Bus what it knows:
   ```sh
   gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
     --method org.kde.KGlobalAccel.allComponents
   gdbus call --session --dest org.kde.kglobalaccel \
     --object-path /component/lcars_spike_shortcut_desktop \
     --method org.kde.kglobalaccel.Component.allShortcutInfos
   ```
4. Triggered it with `…Component.invokeShortcut _launch` and captured what KDE
   asked systemd to start with `busctl --user monitor org.freedesktop.systemd1`.

## Results

- ✅ **Auto-registered.** Right after `kbuildsycoca6`, kglobalaccel had a
  component `/component/lcars_spike_shortcut_desktop` with action `_launch`,
  active + default key `352321594` = `0x1500003A` = Meta(`0x10000000`) +
  Ctrl(`0x04000000`) + F11(`0x0100003A`).
- ✅ **Launches as a transient systemd unit:**
  `app-lcars\x2dspike\x2dshortcut@<uuid>.service` in `app.slice`, with the
  full session environment (`KDE_APPLICATIONS_AS_SCOPE=1`). That's how
  Plasma launches every app — each gets its own cgroup.
- ⚠️ **The `Exec` line is cached.** kglobalaccel (inside `kwin_wayland`) kept
  launching the *first* version of `Exec` even after the file was edited and
  `kbuildsycoca6` re-ran. Edits need the component removed and re-added
  (see below) or a re-login.
- ⚠️ **`.desktop` escaping:** `\"` inside a quoted `Exec` argument is an
  invalid escape (`KConfigIni: Invalid escape sequence`). Keep `Exec`
  simple — call a script or `qs ipc …` with plain arguments.
- ℹ️ Not written to `~/.config/kglobalshortcutsrc` — the binding comes from
  the `.desktop` file's default and lives in kglobalaccel's memory until the
  user changes it in System Settings.
- ✅ **Physical key press** confirmed via the S10 spike's
  `lcars-spike-peek.desktop` (same mechanism, Meta+Ctrl+F10): each press
  started `app-lcars\x2dspike\x2dpeek@….service`.
- ✅ **Unregistering works:** deleting the `.desktop` file + `kbuildsycoca6`
  removed the component from kglobalaccel immediately. So to change an
  `Exec`: remove + `kbuildsycoca6`, then add + `kbuildsycoca6`.

## Decision

Use the hidden `.desktop` + `X-KDE-Shortcuts` mechanism for the launcher
(`lcars-launcher.desktop`) and terminal (`lcars-terminal.desktop`, `F12`).
The installer must write the final `Exec` once and not expect later edits to
apply until kglobalaccel reloads. `Exec` lines stay escape-free.
