# Plan: LCARS overlays own the rails and panels while active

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

Two of the overlays (`MonitorPicker`, `ConfigWindow`) are floating
`FloatingWindow`s. They are ordinary desktop windows that the compositor
decorates and places, and they have no LCARS chrome of their own. They sit on
top of the desktop frame, which keeps showing the desktop's content. The
launcher and switcher are full-area layer-shell overlays, which is the model
the user wants for all of them.

The request: LCARS overlays should behave like the launcher, not like windowed
applications. While an overlay is active, its rails and panels should replace
the desktop's rail and panel content. The chrome should stay visible regardless
of the desktop's AUTOHIDE state, and the launcher should stop drawing its own
copy.

## 2. Goals

1. An overlay can declare the content of the left rail and of the top and
   bottom panels it wants (for example: category buttons, a section list, a
   title, a close button).
2. While an overlay is active, the frame shows that content instead of the
   desktop content.
3. While an overlay is active, the chrome is visible even when
   `Config.frameMode` is `hidden` (and is not forced into `full` otherwise;
   see decision D1).
4. Every overlay is a full-area layer-shell surface inside the frame, like the
   launcher. None of them is a `FloatingWindow`.
5. The launcher uses the same mechanism, and its private rails and panels are
   removed.
6. When no overlay is active, behaviour is unchanged (no regression to AUTOHIDE,
   applet peek, primary/secondary screens, hit regions).

## 3. Current facts that constrain the design

- `Frame.targetLevel` (Frame.qml ~line 67) comes from `Config.frameMode` only.
  The hide/reveal sequences (`hideSeq`, `revealSeq`, `Phases`) animate
  `leftLevel` and `edgeLevel`, and `win.visible` is `Math.min(leftLevel,
  edgeLevel) < 1.999`.
- `win.mask` is `hits` (the rectangles of the visible chrome) unless a peek is
  open, in which case it is `null` (the whole window takes input). A
  overlay-driven chrome must update `hits` as well, or clicks pass through.
- Secondary screens have no left column and no elbows. Their clock and
  stardate go into the top panel (`!frame.primary` items, Frame.qml ~313–343).
- The launcher and switcher are layer-shell overlays (`WlrLayer.Top`, with
  `exclusiveZone: 0`). The frame's zone reservers keep them inside the
  application area.
- `Overlays` already holds one-at-a-time flags (`launcherOpen`,
  `switcherOpen`) and the window flags (`monitorsOpen`, `configOpen`,
  `galleryOpen`). The IPC and launcher entries set these flags. Once all
  overlays are full-area, the flags can share one "active overlay" state.
- `Config.frameMode` is persisted in `state.json`. An overlay must not
  overwrite it, so that the desktop's mode is back when the overlay closes.

## 4. Proposed design

### 4.1 A "chrome" contract

Introduce `services/Chrome.qml` (singleton) that holds the active overlay's
descriptor:

```
Chrome.active        // false, or true while an overlay owns the chrome
Chrome.owner         // "" or the id of the active overlay ("config", "launcher" ...)
Chrome.rail          // [Component]  – Applets replacing LeftColumn's content
Chrome.topPanel      // [Component]  – Applets replacing the top panel's content
Chrome.bottomPanel   // [Component]  – Applets replacing the bottom panel's content
Chrome.request(id, { rail, topPanel, bottomPanel })   // an overlay claims the chrome
Chrome.release(id)                                    // only if it is the owner
Chrome.displaced(id)                                  // signal: id lost the chrome
```

- Each part is a **list of `Component`s, one per `Applet`**. The rail finds
  applets among its panel's children, so the frame instantiates each Component
  inside its panel (a Loader would nest them, and the rail would not see them).
  Each frame instance creates its own copies, so every screen gets its own
  applets; `primary` decides whether the rail is shown.
- Ownership is single. A second `request` while one is active displaces the
  current owner (decision D3, newest wins) and the displaced overlay closes.
- Overlays call `request` when they open and `release` when they close. A
  `LazyLoader`-driven overlay is destroyed on close, so `Component.onDestruction`
  must also release.

### 4.2 Frame changes

- `Frame.qml` gets an **effective level**:

  ```
  readonly property int targetLevel:
      Chrome.active !== null ? Chrome.minLevel : (desktop level from Config.frameMode)
  ```

  `Chrome.minLevel` is `0` (full, decision D1). Hidden is never used while an
  overlay is active, which meets goal 3 without touching `Config.frameMode`.
- The left column and the top and bottom panels show `Chrome.rail` and
  `Chrome.topPanel`/`Chrome.bottomPanel` through a `Loader` when an overlay is
  active, and the desktop items otherwise. The desktop items stay in the tree
  and are only hidden, so their state (media, tasks, clock) is not reset.
- The swap is animated by `Chrome.swap` (0 to 1). `Config.overlaySwap` picks
  the style: tuck (default), roll, cascade, or colour. The animated panels are
  clipped so they never draw over the rails or elbows. See DesignConventions.md 3.4.
- `hits` and the `mask` need no structural change. They already follow the
  drawn geometry, so they follow the swapped content as long as the overlay's
  content keeps the same size rules.
- Hiding the desktop's autohide sequence while an overlay is active must not
  animate the overlay's chrome away. While `Chrome.active` is set the target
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

### 4.4 Config, Monitors and Gallery become overlays

- Each one is a full-area layer-shell `PanelWindow`, built the same way as
  `Launcher.qml`: a black backdrop covering the application area, and its
  main content inside it. Each requests the chrome on show and releases it on
  close.
- `ConfigWindow.qml` and `MonitorPicker.qml` stop being `FloatingWindow`s. Their
  own title bars and CLOSE buttons move into the chrome (4.6). Their layouts
  (`ColumnLayout` with a header row) become the main content only.
- Gallery is a development tool (`LCARS_GALLERY`). It is a dev-only overlay on
  the same mechanism (Q1 in section 5).

### 4.5 Keyboard and input

- While an overlay is active the frame's `WlrLayershell.keyboardFocus` stays
  `None` unless a peek is open, as today. The overlay's own window keeps
  focus. Esc closes the overlay (`Overlays` flag reset), which releases the
  chrome.
- Tab and Shift+Tab cycle the sections of an overlay's left rail, wrapping at
  both ends. The launcher sets the rule (Key_Tab forward, Key_Backtab for
  Shift+Tab). Config follows it; Monitors and Gallery have no sections, so Tab
  does nothing there.
- Overlays fade out rather than vanish. Each one is always loaded, with a
  `progress` value that animates to the `Overlays` flag, and it unmaps and
  releases the chrome only once the fade has finished (Launcher, Switcher,
  ConfigWindow, MonitorPicker and Gallery all use this).

### 4.6 Per-overlay split: rail, top panel, main content

Proposed split for review. Nothing here is built yet.

| Overlay | Left rail | Top panel | Main content |
|---|---|---|---|
| Launcher | Category buttons (ALL plus `Apps.groups`), beside the white rail segment. Tab and Shift+Tab cycle them. | Title and result counter (the header) | Full-area black backdrop, the search field above the list, then the scrolling app list for the selected category |
| Switcher | Thin header column (`Theme.leftRailWidth`) with the window count | Title | The filter field above the window cards, then the window cards in a grid |
| Config | Section list (AUTOHIDE, DISPLAY, WALLPAPER), which switches the main content to one section at a time, and CLOSE | Title ("LCARS CONFIGURATION") and a note that changes save at once | The `SettingRow` controls for the selected section only |
| Monitors | Count (`Monitors.count / Monitors.max`) and CLOSE | Title ("SYSTEM MONITORS") and the instruction or limit warning | The monitor cards (live `MonitorReadout`, SHOWN/HIDDEN, note) in a Flow |
| Gallery (dev only) | CLOSE only (no sections) | Title ("LCARS COMPONENT GALLERY") | The component sections, scrolling, below the top panel |

Decided during review:

- Q1. Gallery stays a dev-only overlay on the same mechanism.
- Q2. The launcher search field stays in the main content, directly above the
  list. The top panel holds only the title and counter, because the panel is too
  cramped for typing.
- Q3. The Config section list switches the main content between sections, one
  visible at a time. This matches current desktop settings paradigms.
- Q4. The Switcher filter field stays in the main content, above the window
  cards.

## 5. Decisions the user needs to make

- **D1 — decided: full chrome while an overlay is open.** The rails and panels
  are shown in full, regardless of `Config.frameMode`.
- **D2 — decided: every overlay is a full-area overlay.** Config, Monitors and
  Switcher, like the launcher, are full-area layer-shell surfaces. The
  application area belongs to the overlay, and no overlay is a windowed
  application. Gallery is a development-only item (Q1).
- **D3 — decided: newest wins.** When an overlay asks for the chrome while
  another overlay owns it, the previous overlay is closed and the new one takes
  the chrome.
- **D4 — decided: primary screen only.** The overlay's rail and panels show on
  the primary screen. Secondary screens keep their desktop content (clock and
  stardate in the top panel), as today.
- **D5 — decided: AUTOHIDE is unavailable while an overlay is open.** The
  AUTOHIDE button is hidden from the rail while an overlay is active, so
  `Config.frameMode` cannot change during an overlay. It returns when the
  overlay closes.
- **Q1 — Gallery.** Decided: a dev-only overlay on the same mechanism.
- **Q2 to Q4.** Decided in 4.6: search and filter stay in the main content, and
  the Config sections switch one at a time.
- **Q1 — Gallery.** Decided: a dev-only overlay on the same mechanism.
- **Q2 to Q4.** Decided in 4.6: search and filter stay in the main content, and
  the Config sections switch one at a time.

## 6. Phases

1. **Chrome service and a Frame switch.** Add `services/Chrome.qml`, the
   effective level, and the rail/top/bottom `Loader` swap. Test with a
   throw-away overlay that requests a rail with two buttons (nested dev run,
   `dev-nested.sh`, `qs ipc`).
2. **Hidden-mode override.** Verify that with `frameMode = hidden` an overlay
   brings the chrome back, and that closing the overlay hides it again. Check that
   `win` is mapped during the reveal and the hit mask follows.
3. **Port the launcher.** Move its category column and search into the chrome,
   and delete its private header and column. Check keyboard focus, Esc, Enter,
   the group cycling (Tab) and the close animation.
4. **Port the overlays.** ConfigWindow first (rail with section list and CLOSE,
   top panel with title), then MonitorPicker. Convert each from `FloatingWindow`
   to a full-area layer-shell surface. Gallery follows Q1.
5. **Secondary screens and multi-monitor.** Confirm D4 (primary only), then check a second
   output in the nested dev run (`--outputs 2`).
6. **Docs.** Update PLAN.md (the chrome contract, the LCARS overlays section and
   the state rules) and the file headers of Frame, Launcher and ConfigWindow.

## 7. Risks

- **Mask and hit regions.** A swapped rail with a different width changes the
  hit rectangles. A wrong mask means clicks fall through the chrome, or the
  chrome blocks the desktop. Test each swap.
- **Lost state.** The desktop items must keep their state while hidden by an
  overlay (the Loader approach in 4.2 avoids re-creation). Verify that media and
  task state survive an overlay open and close.
- **Animation fights.** A `frameMode` change during an overlay must not restart
  the hide sequences. The effective-level binding must be checked against the
  sequences in `Frame.qml`.
- **Ownership leaks.** An overlay that is destroyed without `release` (a crash, or
  the LazyLoader unloading it) would leave the chrome stuck. Use
  `Component.onDestruction` and a check in `Chrome` that the owner still exists.
- **Launcher regression.** The launcher is the most-used overlay, so its
  keyboard flow and close animation must be re-checked after the port.

## 8. Verification

- Nested dev run with a single output, then two outputs (`dev-nested.sh
  --outputs 2`).
- For each overlay: open, check the chrome, change `frameMode` through
  `qs ipc -c lcars call frame setMode hidden`, close, and check the desktop
  mode is back.
- Check no QML errors in the log (the existing harmless Button `enabled`
  warning is expected).
- A live login test is needed only at the end, after the approved change.
