# S11 — Slide animation + input mask

**Question:** Can a layer-shell panel slide in/out smoothly by animating its
*content* (the compositor can't move layer surfaces), and can an input
`mask` let clicks pass through the transparent parts of the surface?

Code: `../10-keyboard-peek/shell/shell.qml` (shared with S10).
The surface is full width × 320 px; the visible panel is 60% wide, centered;
`mask: Region { item: panel }`; `y` animated with a `Behavior`
(`NumberAnimation`, 220 ms, `OutCubic`). Triggered with
`qs ipc -p <abs>/shell call s10 toggle`.

## Results

- ✅ **Click-through:** clicks left/right of the panel, inside the
  transparent part of the 320 px strip, reached the windows underneath.
- ✅ **Slide-in smooth.**
- ❌→✅ **Slide-out was "quick but not smooth"** at first. Cause: the window
  used `visible: shown || slide.running`. When `shown` flips to false the
  binding re-evaluates *before* the Behavior's animation starts, so for an
  instant both are false → the surface is unmapped, then re-mapped when the
  animation starts. **Fix:** a separate `mapped` flag set true on show and
  cleared in the animation's `onRunningChanged` when it stops while hidden;
  `visible: mapped`. After the fix Brad confirmed: **smooth**.
- ℹ️ The fix was applied while the spike was running — it live-reloaded
  (another S6 confirmation).

## Decision

Pattern for every sliding surface (drop-down terminal, peek frame,
launcher, notifications):
- surface stays the full target size; animate the content;
- `mask: Region { item: <visible content> }`;
- `visible` driven by an explicit `mapped` flag that is cleared only when
  the hide animation finishes.
