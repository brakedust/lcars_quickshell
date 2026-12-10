# LCARS Design Conventions

This document records the design language and behaviors LCARS has settled on so far. It is a
guide for designing and building new features. For the phased plan that produced the overlay
system, see [tool-window-chrome-plan.md](./tool-window-chrome-plan.md). For the overall project,
see [PLAN.md](./PLAN.md).

## 1. Lingo

Use these terms consistently in code, comments, IPC names, and conversation.

| Term | Meaning |
| --- | --- |
| **Frame** | The LCARS border around the desktop: left column, top and bottom panels, and elbows. Built by `modules/Frame.qml`. |
| **Left column** | The left rail plus the left panel, together. Its width is `Theme.columnWidth`. |
| **Rail** | A thin coloured bar along one edge of the frame (`Theme.railThickness`). The left rail holds the vertical applets. |
| **Panel** | The content area beside a rail: the top panel, bottom panel, or left panel. Panels hold applets in rows. |
| **Applet** | One self-contained LCARS widget placed in a rail or panel. Built on `lcars/Applet.qml`. Applets can be peeked and collapsed. |
| **Icon applet** | An applet that shows only an icon on the panel, similar to a system tray icon. When the user activates the icon, the icon hides and the applet's panel opens from its segment. See 2.1. |
| **Segment** | One visible block of a rail or panel, built from `lcars/Pill.qml`. Applets are made of segments. |
| **Elbow** | The curved corner where a rail meets another rail or panel. Full-size elbows have `elbowOuterRadius` and `elbowInnerRadius`. Thin elbows (Rails mode) use the `rail*Radius` tokens. |
| **Chrome** | The set of left rail, top panel and bottom panel that the frame lends to an active overlay. Owned by `services/Chrome.qml`. |
| **Overlay** | A full-area layer-shell surface that takes over the chrome while open: Launcher, Switcher, Config, Monitors, Gallery. See section 3. |
| **Peek** | A brief slide-out of a collapsed applet so its state is visible without opening the frame. |
| **Panel hiding** | Each panel (left column, top edge, bottom edge) hides on its own, leaving its rail visible. Hiding the left panel also shrinks the top and bottom elbows to rails. The settings are `Config.leftHidden`, `topHidden` and `bottomHidden`. |
| **Hide handle** | The blue block at the right end of the top or bottom rail (`Frame.qml`). Clicking it toggles that panel. It is not a segment: the rail stops a gap short of it, its neighbour's right end is square, and applets stay clear of it. Width is `Config.topHandleWidth`. |
| **Box** | A rectangular label block, `lcars/Box.qml`. Variants: `outline`, `panel`, `highlight`, `primary`. |
| **Button** | An interactive block, `lcars/Button.qml`. Visual states: normal, hover, pressed, active (toggled), primary, disabled. |
| **Readout** | A system-monitor panel, `lcars/Readout.qml`, usually holding a `Gauge`. Height is `Theme.readoutHeight`. |
| **Gauge** | A segmented horizontal meter of `cells` cells, the first `level` of them lit. |
| **Keypad** | A grid of small cells, `lcars/Keypad.qml`, sized by `Theme.keypadCellWidth` and `keypadCellHeight`. |
| **Hairline** | A thin outlined shape, `lcars/Hairline.qml`, with corner radius `Theme.hairlineRadius`. |
| **Row** | One line of controls in a panel. Height is `Theme.rowHeight`. |
| **Labels** | Short, uppercase, in the LCARS voice: `CLOSE`, `ACCESS`, `AUTOHIDE`, `LCARS COMPONENT GALLERY`. |

## 2. Visual language

- **Colours** come only from `Theme` (`slate100` to `slate900`, `coral`, `blue`, `blueDim`, `red`, `hairline`, `black`, `white`). Do not add new colours inline.
- **Type** uses Antonio, uppercase, with medium weight, through `lcars/Label.qml`. The sizes are `Theme.fontMicro`, `fontLabel`, `fontBody`, `fontItem`, `fontValue`, `fontHeadline`, and `fontDisplay`. Choose the nearest token rather than a literal size.
- **Scaling**: every metric is a base value in `Theme` wrapped in `Theme.px(base, min)`, which scales by `uiScale`. Fonts use `Theme.font(base)`. Never hard-code pixel sizes in a component. The one exception is `borderWidth`, which is not rounded to whole pixels.
- **Spacing**: `Theme.gap` separates segments, boxes, and panels. `Theme.labelPadding` insets text inside boxes. `Theme.railGap` separates a rail from panel content. `panel.appletMargin` (Config, 0…20, default 8) sets how far a rail segment overhangs its content.
- **Corners**: LCARS corners are capped. A pill end uses a radius of half its height (`capRadius`), so segments read as rounded bars.
- **Motion**: use `Theme.animFast` (150 ms) for hover and colour changes, and `Theme.animNormal` (220 ms) for panels and peeked applets sliding. Use `Theme.easing` (OutCubic) for all of them. Do not add other durations or curves without a reason.

### 2.1 Icon applets

An icon applet is a compact applet whose resting state is a single icon on the panel, like a
system tray icon. When the user activates the icon, the applet's panel is shown in place of the
icon.

- **Resting state**: only the icon is shown, as one segment in the rail or panel.
- **Activation**: hovering or clicking the segment opens the panel. When the rail slides a hidden panel's applet out, the panel opens instead of the icon. Hide the glyph throughout the full slide-out and return animation; the segment shows its active colour.
- **Dismissal**: the panel closes when the pointer leaves both the segment and the panel, or when the segment is clicked again.
- **Implementation**: `lcars/IconApplet.qml` provides the segment, activation, and popup. The applet's icon is a Component (for example `lcars/BluetoothGlyph.qml`, a QML-drawn glyph), and its panel contents are its default children.
- **Bluetooth** (`modules/BluetoothApplet.qml`) is an example. It shows its glyph and opens its device bay on hover.
- **System tray** (`modules/SystemTrayApplet.qml`) groups StatusNotifier items in an icon applet. Activate an item to open it, use its menu on right-click, and use middle-click for its secondary action.
- **Placement**: group icon-only applets together in the primary top bar, immediately before the Session button.
- **Popup surfaces**: an icon applet's panel is a `PopupWindow` anchored to the applet, as `IconApplet` and `SessionButton` do. Overlays (section 3) are not popups.

### 2.2 Calendar panel

`modules/CalendarPanel.qml` is a month-only popup opened from the primary screen's top-left
frame elbow. It uses Qt Quick Controls `MonthGrid` and `DayOfWeekRow`, with dedicated year
controls that preserve the displayed month. Weekend dates use the coral accent; today's
highlight takes precedence. The right rail shows the ISO week, leap-year status, and year
progress. It has no events or external calendar source.

### 2.3 Notification cards

Notification popups and history entries share the style selected in the configuration
overlay's DISPLAY section. **CLASSIC** is the default and retains the original popup card;
**PILL** uses a black text field, an outlined hairline, and a pill-shaped app title. Use the
same selected style for both live popups and notification history. Critical notifications
retain their red urgency accent in either style.

## 3. Overlays

An overlay is a full-area surface that replaces the frame's chrome while it is open. The user
sees the same rails and panels, but with the overlay's content in the centre.

### 3.1 Behavior rules

- **Chrome ownership (D1, D3)**: an overlay calls `Chrome.request(id, {rail, topPanel, bottomPanel})` when it opens and `Chrome.release(id)` when it closes. Only one overlay owns the chrome. The newest request wins, and the previous owner receives `Chrome.displaced(id)`. `release` does nothing unless the caller is the owner.
- **Full chrome (D1)**: while an overlay is active, the primary frame shows all its panels, whatever their hidden state (`Config.*Hidden` is not changed).
- **AUTOHIDE is hidden (D5)**: the AUTOHIDE control is not offered while an overlay is active.
- **Primary screen only (D4)**: overlays bind `screen: root.primaryScreen` and show only on the primary display.
- **Mutual exclusion**: Launcher and Switcher are exclusive. Use `Overlays.setLauncher()` and `Overlays.setSwitcher()`, not the raw flags, so the other one closes.
- **Esc closes** the overlay from anywhere inside it.
- **Content vs. chrome**: put navigation and actions in the chrome. Put lists, forms, and the main work in the content area. Search and filter fields stay in the content area (Q2, Q4), above the list.
- **Title**: the overlay's title goes in the top panel.
- **CLOSE**: the rail holds a `CLOSE` button at the bottom of the left rail.
- **Sections (Q3)**: if an overlay has sections, list them in the left rail. Selecting a section switches the content area.
- **Tab and Shift+Tab**: they cycle sections with wrap-around. The Launcher sets the precedent. Shift+Tab arrives as `Qt.Key_Backtab`, not `Qt.Key_Tab`, so handle both. Overlays without sections ignore Tab.
- **Fade out**: overlays fade in and out. They do not disappear instantly. See 3.2.
- **Dev-only (Q1)**: the Gallery is a dev tool. It is not a user feature.

### 3.2 Fade lifecycle

Every overlay follows the same lifecycle, as in `modules/Launcher.qml`, `modules/Switcher.qml`,
`modules/ConfigWindow.qml`, `modules/MonitorPicker.qml`, and `dev/Gallery.qml`:

1. The window is always loaded, as a `PanelWindow`, and sets `visible: mapped`.
2. `readonly property bool open` binds to its flag in `services/Overlays.qml`.
3. `property real progress` animates with `Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }`.
4. On open, set `mapped = true`, call `Chrome.request`, set `WlrLayershell.keyboardFocus` to `Exclusive`, and focus the backdrop with `Qt.callLater`.
5. On close, set `Chrome.release` as soon as `open` becomes false, in the same handler that starts the fade, so the panels swap back while the content fades out. Then animate `progress` to 0. When it reaches 0 and `open` is false, set `mapped = false` and set keyboard focus to `None`.
6. Content opacity is bound to `progress`.

Do not use `LazyLoader` or `FloatingWindow` for overlays. Both break the fade.

### 3.4 Chrome swap styles

When an overlay takes the chrome, the panels leave and the overlay's panels arrive. The style is set by `Config.overlaySwap` and chosen in the LCARS configuration overlay, DISPLAY page, OVERLAY SWAP:

- **TUCK** (default): the outgoing panels slide up or down, out of the rail, and the incoming panels slide in from the same side.
- **ROLL**: the outgoing panels slide sideways along the rail (the left panel goes up, and the top and bottom panels go left).
- **CASCADE**: the applets in a panel stagger in and out, one after another, so the panel reads as a sequence.
- **COLOUR**: the rail applets flash coral at the midpoint of the swap, and the panels cross-fade.

Rules for every style:

- Animated panels are clipped to the panel zone. They must never draw over the rails or the elbows.
- The rail itself does not move during a swap. Only the panels change.
- Every style reverses on close.
- The rail's applet source switches at `Chrome.swap >= 0.5`, or during a handover.
- **Overlay to overlay (handover)**: when a newer overlay takes the chrome from an open one, the outgoing overlay's chrome slides out with the chosen style, the new parts are installed while the panels are off screen, and they slide back in. Desktop items stay hidden for the whole handover. The rail keeps showing applets throughout.
- A release at close and an overlay's own fade run together, so the swap-out and the fade happen at the same time.

### 3.3 Keys

Keys are handled in a single `Keys.onPressed` `switch` on `event.key`, with `event.accepted = true` for handled keys. Clicks must not steal keyboard focus, so `lcars/Button.qml` keeps the default `NoFocus` policy.

Global shortcuts are KDE shortcuts, not Quickshell ones. Each one is a `lcars-*.desktop` file in `session/` with `X-KDE-Shortcuts`, listed in `SHORTCUT_FILES` in `scripts/common.sh`. Current bindings: Meta+Space launcher, Meta+X switcher, Meta+Shift+L left panel, Meta+Shift+T top panel, Meta+Shift+B bottom panel, Meta+S configuration. The LCARS configuration overlay's KEYBOARD page lists them.

## 4. Code conventions

- **Components**: one component per file, named after the file. The root object is the component. Set properties from outside with `Name { prop: value }`.
- **Singletons**: most `services/` files and `lcars/Theme.qml` use `pragma Singleton`. `Splash.qml` is a plain component.
- **State**: `Overlays` holds flags. `Chrome` holds chrome ownership. `Theme` holds tokens. Do not keep these in a component's local state.
- **Bindings over imperative code**: derive appearance from state with bindings, as `Button.qml` does with `visualState`. Avoid imperative restyling.
- **IPC**: every user-facing toggle has an `IpcHandler` in `shell.qml` under a `target`: `frame`, `gallery`, `monitors`, `config`, `launcher`, `switcher`, `shell`, `theme`. Call them with `qs ipc -c lcars call <target> <function>`.
- **Dev env**: `LCARS_GALLERY=1` opens the Gallery at start-up.

### 4.1 Comments

Keep comments short and only where something needs explaining. Header comments in the QML
files explain QML basics once, for a developer new to QML. Do not comment obvious code.

### 4.2 Verification

- Test on the live session with `qs -c lcars`. Reload with `qs ipc -c lcars call shell reload`, which may need 4 to 5 seconds and may print "Not ready to accept queries yet."
- Read only the newest lines of `qs log -c lcars`. The log accumulates across reloads.
- Screenshots (`spectacle -b -n -f -o file`) are too slow to catch an animation mid-fade.

## 5. Adding a new overlay

1. Decide the content. Put navigation and actions in the rail and title in the top panel. Put the main work in the content area.
2. Add an `open` flag in `services/Overlays.qml`. If it is mutually exclusive with another overlay, add a `setX()` helper.
3. Create the window in `modules/` (or `dev/` if it is dev-only) using the fade lifecycle in 3.2. Set `screen: root.primaryScreen`.
4. Build the chrome parts as `Component`s of `Applet`s. Always include a `CLOSE` rail button and an Esc handler.
5. If there are sections, implement Tab and Shift+Tab with wrap-around, matching the Launcher.
6. Add an `IpcHandler` in `shell.qml` and wire the flag into it.
7. Check that the chrome is handed back on close, and that a newer overlay displaces this one.
8. Update [tool-window-chrome-plan.md](./tool-window-chrome-plan.md) if the overlay changes the plan.
