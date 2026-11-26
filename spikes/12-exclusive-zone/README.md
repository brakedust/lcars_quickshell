# S12 — Exclusive zone → maximized windows resize (once)

**Question:** Auto-hide relies on KWin recomputing the work area from
layer-shell exclusive zones. Does changing a panel's `exclusiveZone` resize
maximized windows, promptly and in a single step?

## How we tested

`shell/shell.qml`: a 60 px `PanelWindow` on `WlrLayer.Top` whose
`exclusiveZone` is a property, an `IpcHandler` (`s12.setZone(int)`,
`s12.fullscreen()`), and a `TasksModel` watching the `Geometry` /
`IsMaximized` / `IsFullScreen` roles of one test window (matched by
`AppPid`). The test window is maximized via
`tasks.requestToggleMaximized(tasks.makeModelIndex(index))`.

```sh
konsole --separate -e sleep 20 &           # test window, closes itself
S12_PID=$! timeout 25 qs -p <abs path>/shell &
qs ipc -p <abs path>/shell call s12 setZone 0
qs ipc -p <abs path>/shell call s12 setZone 60
qs ipc -p <abs path>/shell call s12 fullscreen    # → S15
```

## Results

| Event | Window geometry (x y w×h) | Delay after zone change |
|---|---|---|
| maximized, zone 60 | `0 60 1920×974` | — |
| zone → 0 | `0 0 1920×1034` | ~14 ms, one update |
| zone → 60 | `0 60 1920×974` | ~10 ms, one update |
| fullscreen | `0 0 1920×1080` | — |

- ✅ Maximized windows follow the exclusive zone immediately, one geometry
  change per zone change — the "animate frame, change zone once" design
  works.
- ℹ️ Available height 1034 = 1080 − 46: the current Plasma panel's own
  exclusive zone at the bottom. Zones from different layer surfaces on the
  same edge add up.
- ℹ️ `TasksModel` can also *drive* windows (`requestToggleMaximized`,
  `requestToggleFullScreen`) — useful for task-row actions.
- ⚠️ Harness lessons: `qs -p` needs an **absolute** path (a bare `shell`
  failed; `.` worked); `(i, o) => if (…) …` is a syntax error in QML JS —
  use braces.

## Decision

Core auto-hide assumption confirmed. Keep exclusive-zone changes discrete
(after hide animation / before show animation).
