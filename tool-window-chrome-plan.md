# Plan: tool windows own the rails and panels while active

Status: PLAN ONLY. Nothing is implemented until the user approves.

## 1. Problem

Today the LCARS chrome has two separate owners:

- **The desktop frame** (`shell/modules/Frame.qml`). It draws the left column
  (`LeftColumn.qml`), the top and bottom edges, the elbows and the panels
  (clock, media, session, tasks). Its visibility follows `Config.frameMode`
  (`full` | `rails` | `hidden`), and the frame's own `PanelWindow` (`win`)
  is unmapped at level 2 (hidden).
- **The launcher** (`shell/modules/Launcher.qml`). It is a full-screen
  layer-shell `PanelWindow` with its own header (`OverlayHeader.qml`), its own
  category column and its own search panel. It duplicates the rail and panel
  look instead of reusing the frame's.

The floating tool windows (`ConfigWindow`, `MonitorPicker`, `Gallery`) have no
chrome of their own. They sit on top of the desktop frame, which keeps showing
the desktop's content.

The request: while an LCARS tool window is active, its rails and panels should
replace the desktop's rail and panel content. The chrome should stay visible
regardless of the desktop's AUTOHIDE state, and the launcher should stop
drawing its own copy.

## 2. Goals

1. A tool window can declare the content of the left rail and of the top and
   bottom panels it wants (for example: category buttons, a back button, a
   title, a close button).
2. While a tool window is active, the frame shows that content instead of the
   desktop content.
3. While a tool window is active, the chrome is visible even when
   `Config.frameMode` is `hidden` (and is not forced into `full` otherwise;
   see decision D1).
4. The launcher uses the same mechanism, and its private rails and panels are
   removed.
5. When no tool is active, behaviour is unchanged (no regression to AUTOHIDE,
   applet peek, primary/secondary screens, hit regions).

## 3. Current facts that constrain the design

- `Frame.targetLevel` (Frame.qml ~line 67) comes from `Config.frameMode` only.
  The hide/reveal sequences (`hideSeq`, `revealSeq`, `Phases`) animate
  `leftLevel` and `edgeLevel`, and `win.visible` is `Math.min(leftLevel,
  edgeLevel) < 1.999`.
- `win.mask` is `hits` (the rectangles of the visible chrome) unless a peek is
  open, in which case it is `null` (the whole window takes input). A
  tool-driven chrome must update `hits` as well, or clicks pass through.
- Secondary screens have no left column and no elbows. Their clock and
  stardate go into the top panel (`!frame.primary` items, Frame.qml ~313–343).
- The launcher and switcher are layer-shell overlays (`WlrLayer.Top`, with
  `exclusiveZone: 0`). The frame's zone reservers keep them inside the
  application area.
- `Overlays` already holds one-at-a-time flags (`launcherOpen`,
  `switcherOpen`) and the floating-window flags (`monitorsOpen`, `configOpen`,
  `galleryOpen`). The IPC and launcher entries set these flags.
- `Config.frameMode` is persisted in `state.json`. The tool window must not
  overwrite it, so that the desktop's mode is back when the tool closes.

## 4. Proposed design

### 4.1 A "chrome" contract

Introduce `services/Chrome.qml` (singleton) that holds the active tool's
descriptor:

```
Chrome.active        // null, or the id of the active tool ("config", "launcher" ...)
Chrome.rail          // Component | null   – replaces LeftColumn's content
Chrome.topPanel      // Component | null   – replaces the top panel's applets
Chrome.bottomPanel   // Component | null   – replaces the bottom panel's applets
Chrome.request(id, { rail, topPanel, bottomPanel })   // a tool claims the chrome
Chrome.release(id)                                    // only if it is the owner
```

- Ownership is single: a second `request` while one is active is refused
  (or takes over, if the newer request is a launcher from the same screen;
  see decision D3).
- Tools call `request` in `onVisibleChanged`/`Component.onCompleted`, and
  `release` on close. A `LazyLoader`-driven window is destroyed on close, so
  `Component.onDestruction` must also release.
- Descriptors are `Component`s so that the frame can instantiate them per
  screen (each `Frame` instance gets its own copy, `primary` decides whether the
  rail is shown).

### 4.2 Frame changes

- `Frame.qml` gets an **effective level**:

  ```
  readonly property int targetLevel:
      Chrome.active !== null ? Chrome.minLevel : (desktop level from Config.frameMode)
  ```

  `Chrome.minLevel` is `0` (full) or `1` (rails), chosen by the tool (decision
  D1). Hidden is never used while a tool is active, which meets goal 3 without
  touching `Config.frameMode`.
- The left column and the top and bottom panels show `Chrome.rail` and
  `Chrome.topPanel`/`Chrome.bottomPanel` through a `Loader` when a tool is
  active, and the desktop items otherwise. The desktop items stay in the tree
  and are only hidden, so their state (media, tasks, clock) is not reset.
- `hits` and the `mask` need no structural change. They already follow the
  drawn geometry, so they follow the swapped content as long as the tool's
  content keeps the same size rules.
- Hiding the desktop's autohide sequence while a tool is active must not
  animate the tool's chrome away. While `Chrome.active` is set the target
  level is fixed, so the sequences are not started by `frameMode` changes.

### 4.3 Launcher changes

- `Launcher.qml` stops drawing its own header and category column. It calls
  `Chrome.request("launcher", { rail: <category buttons>, topPanel: <search
  and title> })`. The category buttons and the search field move into small
  components reused by the rail and the top panel.
- The full-area black backdrop and the result list stay in the launcher
  window, since they are the application area, not chrome.
- Esc, Enter and the ESC CLOSE button still close via `Overlays.setLauncher`.
  `Chrome.release("launcher")` runs with the close, so the chrome returns to
  the desktop content.

### 4.4 Floating tool windows (Config, Monitors, Gallery)

- Each one requests the chrome on show and releases it on close. The rail
  holds a `CLOSE` button and the window's title; the top panel holds the
  section names (for example AUTOHIDE / DISPLAY / WALLPAPER in ConfigWindow).
- The floating window itself stays a `FloatingWindow` (decision D2 can
  change this).

### 4.5 Keyboard and input

- While a tool is active the frame's `WlrLayershell.keyboardFocus` stays
  `None` unless a peek is open, as today. The tool's own window keeps
  focus. Esc closes the tool (`Overlays` flag reset), which releases the
  chrome.

## 5. Decisions the user needs to make

- **D1 — level while a tool is active.** Options:
  (a) full chrome (rails and panels) while any tool is open, ignoring the
  desktop mode (recommended: matches "rails and panels should be shown
  regardless of the UI visibility state");
  (b) rails only, with panels hidden;
  (c) the tool chooses per window.
- **D2 — floating tool windows versus overlays.** Options:
  (a) keep Config, Monitors and Gallery as floating windows, and only give them
  chrome (recommended, smaller change);
  (b) turn every tool into a full-area overlay like the launcher, so the
  application area is always the tool's.
- **D3 — conflicts.** When a tool asks for the chrome while another tool
  owns it: (a) refuse and keep the first (recommended); (b) the newest wins and
  the previous tool is closed; (c) stack, so that release returns to the
  previous owner.
- **D4 — secondary screens.** Show the tool's rail on the primary screen only
  (matches the desktop's rule), or on every screen with a top panel?
- **D5 — desktop hidden mode while a tool is open.** Does the desktop's
  AUTOHIDE button still work while a tool is open (it would change only the
  desktop mode, applied when the tool closes), or is it disabled?

## 6. Phases

1. **Chrome service and a Frame switch.** Add `services/Chrome.qml`, the
   effective level, and the rail/top/bottom `Loader` swap. Test with a
   throw-away tool that requests a rail with two buttons (nested dev run,
   `dev-nested.sh`, `qs ipc`).
2. **Hidden-mode override.** Verify that with `frameMode = hidden` a tool
   brings the chrome back, and that closing the tool hides it again. Check that
   `win` is mapped during the reveal and the hit mask follows.
3. **Port the launcher.** Move its category column and search into the chrome,
   and delete its private header and column. Check keyboard focus, Esc, Enter,
   the group cycling (Tab) and the close animation.
4. **Port the floating windows.** ConfigWindow first (rail with CLOSE, top
   panel with section names), then MonitorPicker and Gallery.
5. **Secondary screens and multi-monitor.** Apply D4, then check a second
   output in the nested dev run (`--outputs 2`).
6. **Docs.** Update PLAN.md (the chrome contract, the tool-window section and
   the state rules) and the file headers of Frame, Launcher and ConfigWindow.

## 7. Risks

- **Mask and hit regions.** A swapped rail with a different width changes the
  hit rectangles. A wrong mask means clicks fall through the chrome, or the
  chrome blocks the desktop. Test each swap.
- **Lost state.** The desktop items must keep their state while hidden by a
  tool (the Loader approach in 4.2 avoids re-creation). Verify that media and
  task state survive a tool open and close.
- **Animation fights.** A `frameMode` change during a tool must not restart
  the hide sequences. The effective-level binding must be checked against the
  sequences in `Frame.qml`.
- **Ownership leaks.** A tool that is destroyed without `release` (a crash, or
  the LazyLoader unloading it) would leave the chrome stuck. Use
  `Component.onDestruction` and a check in `Chrome` that the owner still exists.
- **Launcher regression.** The launcher is the most-used overlay, so its
  keyboard flow and close animation must be re-checked after the port.

## 8. Verification

- Nested dev run with a single output, then two outputs (`dev-nested.sh
  --outputs 2`).
- For each tool: open, check the chrome, change `frameMode` through
  `qs ipc -c lcars call frame setMode hidden`, close, and check the desktop
  mode is back.
- Check no QML errors in the log (the existing harmless Button `enabled`
  warning is expected).
- A live login test is needed only at the end, after the approved change.
