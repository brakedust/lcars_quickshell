# S10 — Layer-shell keyboard focus on KWin + hold-to-peek

**Question:** Can a Quickshell layer-shell surface on KWin take keyboard
focus when shown from a global shortcut, and detect the *release* of the
held shortcut keys (needed for hold-to-peek)?

## How we tested

`shell/shell.qml`: a full-width `PanelWindow` (layer `Top`,
`exclusiveZone: 0`) whose content slides down; `keyboardFocus` is
`Exclusive` while shown, `None` otherwise; a focused `Item` logs
`Keys.onPressed/onReleased`. `IpcHandler` `s10.peek()` (hide on release) and
`s10.toggle()`.

`lcars-spike-peek.desktop` (`X-KDE-Shortcuts=Meta+Ctrl+F10`,
`Exec=qs ipc -p <abs>/shell call s10 peek`) was installed in
`~/.local/share/applications` + `kbuildsycoca6`. Brad held and released
Meta+Ctrl+F10 repeatedly.

## Results

- ✅ **Physical global shortcut works** (also closes S5): every press
  started `app-lcars\x2dspike\x2dpeek@….service`, which ran `qs ipc`.
- ✅ **Focus + release detection works:** after `peek`, the first key the
  user let go of arrived as a release event and hid the panel, e.g.
  `release key=16777249 (Ctrl) mods=Meta` or
  `release key=16777250 (Meta) mods=Ctrl`.
- ℹ️ **No press events** for the already-held keys — expected; they were
  down before the surface got focus.
- ⚠️ **Quick taps can miss the release.** Shortcut → systemd transient unit
  → `qs ipc` → surface mapped + focused takes ~0.3–0.6 s; if the keys are
  released before focus arrives, no release event comes and the panel stays
  up (seen 2× in the log).
- ✅ `Esc` and clicks inside the panel work while it has focus.

## Decision

Hold-to-peek is viable. Add fallbacks: (1) auto-hide after ~4 s without a
release, (2) pressing the peek shortcut again while peeking hides it,
(3) `Esc`/click hides. Consider a lower-latency trigger later (e.g. a
long-lived helper instead of spawning `qs ipc` per press) if 0.3–0.6 s feels
slow.
