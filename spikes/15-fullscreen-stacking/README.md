# S15 — Does KWin stack fullscreen windows above layer `Top`?

**Question:** When an app goes fullscreen, does it cover our frame
(`WlrLayer.Top`), or do we have to hide the frame ourselves?

## How we tested

Reused the S12 setup (`../12-exclusive-zone/shell`): 60 px slate bar on
`WlrLayer.Top`, then `qs ipc … call s12 fullscreen` toggled the test Konsole
to fullscreen via `TasksModel.requestToggleFullScreen`, and took a
screenshot (`spectacle -b -n -f -o …`).

## Result

✅ The fullscreen Konsole covers the **entire** screen (1920×1080) — our
Top-layer bar and the Plasma panel are both hidden behind it
(`fullscreen-over-top-layer.png`, half size). KWin places the active
fullscreen window above layer-shell `Top` (but layer `Overlay` would still
be above it — e.g. the S9 terminal used `Overlay`).

## Decision

Fullscreen auto-hide isn't needed for *visuals*. Keep it for:
- pausing frame work (meter polling, animations) while covered,
- not leaving the frame's exclusive zone pointlessly reserved,
- choosing layers deliberately: frame/terminal on `Top` (covered by
  fullscreen apps), notifications/OSD on `Overlay` only if they should
  appear over fullscreen apps (decide in the notifications spec).
