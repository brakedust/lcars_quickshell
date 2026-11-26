# S8 — Plasma's `org.kde.taskmanager` inside Quickshell

**Question:** KWin doesn't offer `zwlr_foreign_toplevel_manager_v1`, so
Quickshell's `ToplevelManager` can't see windows. Can a Quickshell config
import Plasma's own `org.kde.taskmanager` QML module instead — outside
plasmashell — for the task list, active window, fullscreen detection and
virtual desktops?

## How we tested

`shell/shell.qml` imports `org.kde.taskmanager as TaskManager`, creates a
`TasksModel` (grouping off, no filters) and a `VirtualDesktopInfo`, and logs
every task via an `Instantiator`. API names came from
`/usr/lib64/qt6/qml/org/kde/taskmanager/taskmanager.qmltypes`.

```sh
qs -p spikes/08-taskmanager/shell -v
```

## Results

- ✅ **Loads and works in Quickshell.** All 6 open windows listed with
  `AppName`, title (`display`), `IsActive`, `IsFullScreen`, `IsMinimized`,
  `ScreenGeometry` (`QRect(0, 0, 1920, 1080)`), `VirtualDesktops`.
  `onActiveTaskChanged` fired; VS Code reported `active true`.
- ✅ **`VirtualDesktopInfo`**: `numberOfDesktops` 1, `desktopNames`
  `["Desktop 1"]`, `currentDesktop` = a **UUID**
  (`9950a95b-…`), not an index. Tasks' `VirtualDesktops` are UUID lists too.
- ✅ `TasksModel` has filters we need: `filterByScreen` + `screenGeometry`
  (per-screen task rows), `filterByVirtualDesktop`, `filterByActivity`,
  `filterMinimized`; and actions: `requestActivate`, `requestClose`,
  `requestToggleMinimized`, `requestToggleMaximized`,
  `requestToggleFullScreen`, `requestVirtualDesktops`, `requestNewInstance`.
- ⚠️ **No "switch desktop" method** in `VirtualDesktopInfo`. KWin's D-Bus
  has it: `org.kde.KWin /VirtualDesktopManager`, read-write property
  `current` (UUID), plus `createDesktop(position, name)`,
  `removeDesktop(id)`, `setDesktopName(id, name)`, signal
  `currentChanged`. Verified with a no-op write:
  ```sh
  busctl --user set-property org.kde.KWin /VirtualDesktopManager \
    org.kde.KWin.VirtualDesktopManager current s <uuid>
  ```
  The shell can run this through a Quickshell `Process`.
- ℹ️ Delegate `index` values shift while the model fills in — key tasks by
  identity, not index.

## Decision

Use `org.kde.taskmanager` for tasks, active window, fullscreen state and
desktop info; switch/create/rename desktops via KWin D-Bus (`busctl` in a
`Process`). Desktops are identified by UUID.

**Open spec point:** the mockup's keypad shows 8 desktops but this machine
has 1. Options: keypad shows the real desktops (+ a "+" to create one), or
the installer creates N desktops.
