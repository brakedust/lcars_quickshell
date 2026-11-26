# LCARS Quickshell — Plan

An LCARS-inspired (Picard / Lower Decks era) desktop shell built with
[Quickshell](https://quickshell.org), run as a separate KDE login session that
replaces `plasmashell` while keeping KWin and the rest of Plasma's services.

## Environment

- Fedora, KDE Plasma 6.8.3, KWin Wayland, Plasma Login Manager
- Quickshell 0.2.1 (`qs` / `quickshell`)
- Font: Antonio (variable weight) in `~/.local/share/fonts`
- Displays today: one output, `DP-3` 1920×1080 @ scale 1 (KScreen priority 1)

## Working agreement

- **Planning mode:** this document is developed through discussion; no
  implementation until explicitly started.
- **Learning exercise:** each phase discusses the *why* — system integration
  (systemd, KWin, Wayland protocols, session startup) and Quickshell/QML
  internals — not just the code. Unverified assumptions are marked **(verify)**.

## Approach

Phased Plasma replacement. Day-to-day development happens **inside the
normal Plasma session** (`qs -p shell`, live reload). A dedicated **LCARS**
login session is installed early and is the ultimate target; it gains
functionality as each phase lands.

## Session strategy: "Plasma minus plasmashell"

Keep the full Plasma stack (KWin, kded, powerdevil, kglobalaccel, portals,
polkit agent, KScreen) and swap only the shell layer.

Observed: `systemctl --user show-environment` contains
`DESKTOP_SESSION=/usr/share/wayland-sessions/plasma.desktop`. If the login
manager/startplasma refreshes this on every login, units can tell which session
is running without a custom flag. **(verify** which component imports it, and
that it updates when switching sessions — fallback: a wrapper `Exec` that sets
`LCARS_SESSION=1`**)**

1. **Session entry** — `/usr/local/share/wayland-sessions/lcars.desktop`
   ```ini
   [Desktop Entry]
   Exec=/usr/libexec/plasma-dbus-run-session-if-needed /usr/bin/startplasma-wayland
   TryExec=/usr/bin/startplasma-wayland
   DesktopNames=KDE
   Name=LCARS
   Comment=Plasma session with a Quickshell LCARS shell
   ```
   - Same `Exec`/`TryExec` as `plasma.desktop`.
   - **Decision:** keep `DesktopNames=KDE` → `XDG_CURRENT_DESKTOP=KDE`, so
     portals (KDE file dialogs), KDE app integration, and `OnlyShowIn=KDE`
     autostart entries behave exactly as in Plasma.
2. **Suppress plasmashell** — user drop-in
   `~/.config/systemd/user/plasma-plasmashell.service.d/lcars.conf`:
   ```ini
   [Unit]
   ConditionEnvironment=!DESKTOP_SESSION=/usr/local/share/wayland-sessions/lcars.desktop
   ```
   The normal Plasma session is unaffected.
3. **Start Quickshell** — user unit `~/.config/systemd/user/lcars-shell.service`
   ```ini
   [Unit]
   Description=LCARS Quickshell
   PartOf=graphical-session.target
   After=plasma-workspace.target          # (verify exact ordering target)
   ConditionEnvironment=DESKTOP_SESSION=/usr/local/share/wayland-sessions/lcars.desktop

   [Service]
   ExecStart=/usr/bin/qs -c lcars
   Restart=on-failure

   [Install]
   WantedBy=plasma-workspace.target
   ```
   - No `-d`: systemd owns the process (`Type=simple`).
   - Inherits `WAYLAND_DISPLAY` etc. because `startplasma-wayland` imports the
     session environment into the systemd user manager.
4. **Install/remove/status scripts** — see *Scripts* below.
5. **Fallback** — the regular "Plasma" entry stays in the login screen; from a
   TTY, `systemctl --user restart lcars-shell` or log out.

### Scripts (repo root)

All three: idempotent, `--dry-run` prints every action without doing it,
`sudo -A` only for the system-level step, clear summary at the end.

**Descriptive output (decision):** the scripts narrate what they do and why,
since this is a learning exercise.
- Each step prints a numbered header, a one-line **why**, the **exact
  command** being run (so it can be copied and run by hand), and the result
  (`OK`, `SKIP — already done`, `CHANGED`, `FAIL` + reason).
- Paths are always shown in full; existing state is reported before changing
  it (e.g. "symlink exists → points to X").
- `--dry-run` prints the same narration with `WOULD RUN` instead of running.
- `--quiet` reduces output to step headers + results; `--verbose` adds the
  output of each command.
- Colors only when stdout is a terminal (`NO_COLOR` respected).
- The script source is commented per step with the same explanation.

Example:
```
[3/9] Install the user systemd unit for the LCARS shell
      why: systemd starts `qs -c lcars` only in the LCARS session
           (ConditionEnvironment=DESKTOP_SESSION=/usr/local/share/wayland-sessions/lcars.desktop)
      run: install -m 644 session/lcars-shell.service ~/.config/systemd/user/lcars-shell.service
      run: systemctl --user daemon-reload
      run: systemctl --user enable lcars-shell.service
      result: CHANGED (unit installed, enabled; not started — starts at next LCARS login)
```

**`install-lcars_shell.sh`**
1. Preflight: `quickshell`, `qmltermwidget`, `plasma-workspace`
   (`org.kde.taskmanager`), ImageMagick (`magick`), Antonio font. Missing
   packages → list them and **offer** `sudo dnf install …` (ask first).
2. User level (no root):
   - symlink `~/.config/quickshell/lcars` → `<repo>/shell`
   - `~/.config/systemd/user/lcars-shell.service` + plasmashell drop-in,
     `systemctl --user daemon-reload`, enable the unit
   - `lcars-launcher.desktop`, `lcars-terminal.desktop` →
     `~/.local/share/applications`, then `kbuildsycoca6` so kglobalaccel
     picks up `X-KDE-Shortcuts`
   - seed `~/.config/lcars/config.json` only if absent
   - pre-scale wallpapers → `~/.cache/lcars/wallpapers`
3. System level (`sudo -A`): `lcars.desktop` →
   **`/usr/local/share/wayland-sessions/`** (admin-owned, not
   package-managed). The *actual* installed path is written into the
   `ConditionEnvironment=DESKTOP_SESSION=…` lines, since that variable holds
   the session file's path. **(verify** Plasma Login Manager scans
   `/usr/local/share` — it's SDDM-derived and SDDM's default does; fallback
   `/usr/share/wayland-sessions`**)**

**`remove-lcars_shell.sh`**
- Reverse of install: disable + remove the unit and the plasmashell
  drop-in, `daemon-reload`, remove the symlink and both `.desktop` files
  (+ `kbuildsycoca6`), `sudo -A` remove the session file.
- Keeps user data by default; **`--purge`** also removes
  `~/.config/lcars/` and `~/.cache/lcars/`.
- Never touches the repo or `./wallpapers`.

**`status-lcars_shell.sh`** (doctor)
- Reports each piece: dependencies, symlink target, unit file/enabled/active,
  drop-in present, `.desktop` files and registered shortcuts, session file
  location, config/cache presence, and whether a `lcars` Quickshell instance
  is running (`qs list --all` — shows PID, config path, Wayland display;
  ✅ S6). Read-only.

### Config location

**Decision:** named config via symlink.

```sh
ln -s <repo>/shell ~/.config/quickshell/lcars
qs -c lcars                               # run (dev loop and systemd unit)
qs ipc -c lcars call launcher toggle      # talk to the running instance
```

- Every caller (systemd unit, shortcut, scripts) says `-c lcars`; only the
  symlink knows the repo path. `qs ipc`/`log`/`kill` locate the running
  instance by the same config selector it was started with.
- Only the `lcars` subfolder is linked; `~/.config/quickshell/` stays free for
  other configs. Gotcha: a `~/.config/quickshell/shell.qml` would become the
  "default" config and hide all subfolders.
- Alternatives (not used): `qs -p <path>` / `QS_CONFIG_PATH`.
- ✅ Live reload follows edits through the symlink (~0.5 s, in-place and
  rename saves — S6). Log with `console.info` (`console.log` is debug-level
  and hidden). Add an empty `shell/.qmlls.ini` to enable QML tooling.

### Launcher shortcut

**Decision:** ship a hidden `.desktop` file with `X-KDE-Shortcuts` (the same
convention Konsole/Spectacle use for their default shortcuts).

```ini
# ~/.local/share/applications/lcars-launcher.desktop
[Desktop Entry]
Type=Application
Name=LCARS Launcher
Exec=qs ipc -c lcars call launcher toggle
NoDisplay=true
X-KDE-Shortcuts=Meta+Space               # key TBD
```

- Handled in the shell by an `IpcHandler { target: "launcher" }`.
- Also active in the normal Plasma session (no-op without a running `lcars`
  instance; useful for dev).
- ✅ kglobalaccel registers it automatically after `kbuildsycoca6` and
  launches it as a transient `app-<name>@<uuid>.service` (S5, S10).
  ⚠️ The `Exec` line is cached: to change it, remove the file +
  `kbuildsycoca6`, then re-add + `kbuildsycoca6`. Keep `Exec` free of
  `.desktop` escapes (`\"` is invalid).

### Things plasmashell provides that we must replace

| plasmashell feature        | LCARS replacement (phase)                        |
|----------------------------|--------------------------------------------------|
| Panels / task manager      | Frame + task list (2, 7)                         |
| Wallpaper / desktop layer  | Background `PanelWindow` (2)                     |
| Notifications server       | `NotificationServer` + LCARS popups (6)          |
| Kickoff / KRunner launcher | LCARS app launcher (`DesktopEntries`) (6)        |
| System tray / StatusNotifier | `SystemTray` (7)                               |
| OSDs (volume/brightness)   | LCARS OSD (5)                                    |
| Lock screen                | kscreenlocker still works (KWin); optional LCARS `WlSessionLock` later |

## Visual language (Picard era)

**Reference:** the "LCARS Picard" web template style (thelcars.com) — muted,
slate-dominant, refined. We approximate the *aesthetic* only: no template
code, and no Starfleet/Federation logos or other trademarks.

### Palette (sampled from the reference; `Theme` tokens)

| Token      | Hex       | Use                                              |
|------------|-----------|--------------------------------------------------|
| `slate900` | `#2F3749` | readout panels, scroll marks, hover fill         |
| `slate700` | `#52596E` | box outlines, band segments, unlit meter cells   |
| `slate500` | `#6D748C` | elbows, primary buttons, lower band              |
| `slate300` | `#9EA5BA` | upper band, body text, labels                    |
| `slate100` | `#D2D5DF` | bright band segments, selected/active fill       |
| `white`    | `#F3F4F7` | vertical strips, pressed state                   |
| `coral`    | `#FF977B` | headlines, key values (clock, stardate, %)       |
| `blue`     | `#37A6D1` | titles, lit meter cells, info text               |
| `blueDim`  | `#1A374E` | subtitles                                        |
| `red`      | `#E7442A` | outlined alert/session boxes, threshold cells    |
| `hairline` | `#222835` | thin frame lines                                 |

### Elements

- **Frame edge (decision: single bar, no split band):** an elbow whose
  horizontal arm continues as **one** segmented bar along the screen edge;
  next to it a **content row** (label/value pairs, boxes) and a hairline
  separating it from the application area. Top and bottom edges are mirror
  images (top-left elbow ↔ bottom-left elbow). The "split band" from ver01
  was rejected.
- **Outlined boxes** (1.5 px `slate700`, red for alerts) with right-aligned
  labels; **filled panels** (`slate900`) for readouts.
- **Hairline frames** (1.5 px `hairline`) with a rounded inner corner around
  content regions; optional small `slate900` "scroll mark" on the left edge.
- **Vertical strips** (`white` / `slate300` / `slate700`) beside column groups.
- **Keypad grids** of small outlined buttons (desktops, quick actions).
- **Segmented meters**: `blue` lit, `slate700` unlit, `red` past threshold.
- Typography: Antonio, uppercase. Coral headlines, blue titles, blueDim
  subtitles, slate body; decorative numeric codes (`03-9168`).
- Button states: normal (outline) · hover (`slate900` fill, `slate300`
  outline) · pressed (`white` fill) · active (`slate100` fill) · primary
  (`slate500` fill) · disabled (`slate900` outline/text).
- Motion: subtle; blinking indicators, smooth value transitions.

### Mockups (`mockups/verNN/`)

Hand-drawn SVGs used as the design reference; open in a browser or Inkscape.
Each design iteration gets a new `verNN/` folder (never overwrite an old one).
**Current: `ver03`.**

- `ver01/` — first Picard-style pass (upper panel + split band). Superseded.
- `ver02/`
  - `desktop-frame.svg` — primary 1920×1080. Top: elbow + single bar + top
    row (stardate · active window · TERMINAL toggle · date/clock · tray).
    Left column: CPU/MEM/PWR/NET readouts (meter + number), desktops keypad,
    alert, codes. Bottom: ACCESS elbow (launcher) + row (tasks, now-playing,
    transport, volume, session) + single bar. Notification popup. Dim
    wallpaper credit bottom-right of the application area.
  - `dropdown-terminal.svg` — the primary frame with the drop-down terminal
    open (see *Drop-down terminal*).
  - `secondary-screen.svg` — 2560×1080 (21:9): top row + bar and bottom row +
    bar with pill caps; no left column.
  - `launcher.svg` — app launcher overlay (single-bar top edge).
  - `components.svg` — building blocks incl. the frame edge, states, palette.
- `ver03/` — ver02 + auto-hide:
  - `desktop-frame.svg` — adds the **AUTOHIDE** toggle box in the left column.
  - `autohide-rails.svg` — Rails mode: 14 px bars + 14 px left rail with
    small elbows; blue rail segment = autohide indicator; maximized window
    fills the larger work area.
  - `autohide-hidden.svg` — Hidden mode: no frame, window fills the screen.
  - `autohide-sequence.svg` — storyboard of the LCARS retract animation.
  - other files unchanged copies of ver02.

## Layout, scaling, and screens

### Sizing must be configurable (HD → 4K, any aspect ratio)

- **Logical pixels first.** On Wayland, KWin gives each output a scale
  (e.g. 200% on a 27" 4K). Qt lays QML out in *logical* pixels and renders at
  the device pixel ratio, so a 44 px bar is 44 logical px on HD@1× and 88
  physical px on 4K@2×. Sizes are therefore expressed in logical px and
  respect the user's KDE scale automatically.
- **Our own multiplier on top.** `Theme` exposes base metrics
  (`barHeight`, `sidebarWidth`, `gap`, `outerRadius`, `innerRadius`,
  `fontSize*`) all multiplied by `uiScale` (default 1.0) for taste.
- **Per-screen overrides.** Config may override `uiScale`/metrics by output
  name (`DP-3`, `HDMI-A-1`), e.g. a 4K TV at scale 1 wanting `uiScale: 2`.
- **No absolute coordinates.** Layout uses anchors + Row/Column layouts with
  stretch fillers (the `Bar` filler), so the frame adapts to 16:9, 16:10,
  21:9, 32:9 and portrait. Content that doesn't fit drops lower-priority
  segments (decorative fillers/codes first) rather than overflowing.
- Radii scale with the bar thickness so elbows keep their proportions.

### Configuration file

- `~/.config/lcars/config.json` (user data, outside the repo), loaded with
  `FileView` + `JsonAdapter` (✅ S7: typed load, nested objects, live
  external edits, invalid JSON keeps last values) so edits apply live. Sketch:
  ```json
  {
    "uiScale": 1.0,
    "primaryScreen": "DP-3",
    "screens": { "HDMI-A-1": { "uiScale": 1.5 } },
    "wallpaper": { "mode": "rotate", "intervalMin": 30 }
  }
  ```

### Multi-monitor

- **Primary screen:** full frame — top bar, sidebar, bottom bar (elbows).
- **Other screens:** top + bottom bars only; bars end in pill caps instead of
  elbows. **Decision:** upper panel shows clock/date/stardate, that screen's
  active window, and output name/resolution; bottom row shows that screen's
  tasks. Same vertical metrics as the primary so maximized windows line up.
- **Which screen is primary:** Wayland has no core "primary output" concept.
  KDE tracks output priority (KScreen `priority 1`, published to clients via
  the `kde-output-order-v1` protocol); Quickshell likely doesn't expose it
  **(verify)**. Plan: `primaryScreen` in config by output name, fallback to
  the first entry of `Quickshell.screens`.
- `Variants { model: Quickshell.screens }` creates/destroys per-screen
  windows on hotplug automatically.

## Backgrounds

Space-telescope imagery with licenses that allow use with credit.

### Licensing

- **ESA/Webb** and **ESA/Hubble**: CC BY 4.0 — free to use, but the credit
  line must be shown "clearly and visibly" and not dissociated from the image
  ([esawebb.org/copyright](https://esawebb.org/copyright/),
  [esahubble.org/copyright](https://esahubble.org/copyright/)).
- **NASA**: generally not copyrighted in the US; acknowledge NASA as source;
  NASA logos/insignia are *not* free to use.
- ⇒ **Decision:** each screen shows its wallpaper's **title + credit** as a
  dim readout in the bottom-right corner of the application area (drawn on
  the background layer, so windows cover it). This satisfies the license
  and fits the aesthetic.

### Candidates (verified on the archive pages)

| ID | Title | Full size (px) | Shape | Credit |
|----|-------|----------------|-------|--------|
| [weic2205a](https://esawebb.org/images/weic2205a/) | NIRCam "Cosmic Cliffs" in Carina (Webb) | 14575×8441 | ~16:9 ⭐ | NASA, ESA, CSA, and STScI |
| [weic2207a](https://esawebb.org/images/weic2207a/) | Southern Ring Nebula, NIRCam + MIRI side by side (Webb) | 9284×4310 | ~21:9 ultrawide | NASA, ESA, CSA, STScI, and the Webb ERO Production Team |
| [weic2208a](https://esawebb.org/images/weic2208a/) | Stephan's Quintet, NIRCam + MIRI (Webb) | 12654×12132 | square → crop | NASA, ESA, CSA, and STScI |
| [weic2211a](https://esawebb.org/images/weic2211a/) | Cartwheel Galaxy composite (Webb) | 4685×4312 | square → crop | NASA, ESA, CSA, STScI |
| [weic2301a](https://esawebb.org/images/weic2301a/) | NGC 346, NIRCam (Webb) | 7884×11451 | portrait | NASA, ESA, CSA, STScI, A. Pagan (STScI) |
| [heic0910e](https://esahubble.org/images/heic0910e/) | Carina Nebula, WFC3 visible (Hubble) | 4533×2618 | ~16:9 | NASA, ESA and the Hubble SM4 ERO Team |
| [heic0506a](https://esahubble.org/images/heic0506a/) | Whirlpool Galaxy M51 (Hubble) | 11477×7965 | 3:2 | NASA, ESA, S. Beckwith (STScI), and The Hubble Heritage Team (STScI/AURA) |
| [heic1509a](https://esahubble.org/images/heic1509a/) | Westerlund 2, Hubble 25th anniversary | 8919×6683 | 4:3 | NASA, ESA, the Hubble Heritage Team (STScI/AURA), A. Nota (ESA/STScI), and the Westerlund 2 Science Team |
| [heic1501a](https://esahubble.org/images/heic1501a/) | Pillars of Creation, visible (Hubble) | 6780×7071 | portrait-ish | NASA, ESA/Hubble and the Hubble Heritage Team |
| [weic2216b](https://esawebb.org/images/weic2216b/) | Pillars of Creation, full view (Webb) | 8423×14589 | portrait | NASA, ESA, CSA, STScI; J. DePasquale, A. Koekemoer, A. Pagan (STScI) |

**Downloaded** (2026-11-25): all 10 full-resolution JPEGs (~190 MB) are in
`./wallpapers/<id>.jpg`, with `wallpapers/wallpapers.json` holding title,
short title (for the credit readout), credit, source URL, size and shape.

### Handling

- **Storage (decision):** originals live in the repo at `./wallpapers/`
  with the `wallpapers.json` manifest. They're large (4–40 MB each, up to
  14575 px) — if the repo goes into git, use Git LFS or `.gitignore` the
  JPEGs and keep `fetch.sh` + manifest.
- **Pre-scaling:** decoding a 14575×8441 JPEG costs ~490 MB of RAM, so a
  script makes screen-sized copies (≤ 3840 wide; ultrawide/portrait
  variants as needed) with ImageMagick into a cache dir
  (`~/.cache/lcars/wallpapers/`); the shell loads only those. Qt's
  `Image.sourceSize` can also downscale at decode time.
- **Fitting:** `Image { fillMode: Image.PreserveAspectCrop }` plus a per-image
  focal point so crops keep the interesting part; pick images whose shape
  matches the screen's aspect ratio when possible.
- **Modes:** fixed image, rotate on interval (cross-fade), per-screen choice.
- **Generated option:** a procedural starfield (`ShaderEffect`, subtle slow
  parallax) as a no-download fallback and for "red alert" tinting.
- **Rendering:** wallpaper is a `PanelWindow` on `WlrLayer.Background`
  per screen, below all windows; the LCARS frame stays opaque black.

## Auto-hide

### Modes and toggle

- Frame **mode** per screen: `full` · `rails` · `hidden`.
- **AUTOHIDE** toggle box in the left column (lit = on). On → the frame
  goes to the configured hide mode (`autohide.mode`, default `rails`);
  off → `full`. Persisted in `config.json`.
- **Rails mode:** the frame collapses to the 14 px top/bottom bars and a
  14 px left rail with small elbows (exclusive zones ≈ 20/20/20). A blue
  rail segment is the autohide indicator; clicking it returns to `full`.
- **Hidden mode:** no frame surfaces visible; exclusive zones 0.
- Also scriptable: `qs ipc -c lcars call frame setMode full|rails|hidden`.

### How windows "zoom to fill"

- KWin computes the *work area* (used by maximize and quick-tiling) from
  layer-shell **exclusive zones**. Shrinking the frame's zones makes
  maximized/tiled windows grow automatically; restoring them shrinks
  windows back. No window code needed.
- Floating windows keep their geometry (KWin doesn't move them).
- **Animate the frame, change the zone once:** on hide the frame animates
  out, *then* the zone drops; on show the zone is restored *first*, then the
  frame animates in. Animating the zone itself would make every maximized
  client re-layout each frame.

### LCARS retract animation (decision)

Storyboard: `mockups/ver03/autohide-sequence.svg`. ~340 ms total:
1. Bar segments collapse right→left toward the elbows, staggered (~15 ms
   per segment); content rows fade.
2. Left-column readouts slide into the vertical strip; elbows shrink from
   full size (R 32 / r 14) to rail size (R 20 / r 8).
3. Rails remain (`rails`) or slide off-screen (`hidden`); zones update once.
Reveal plays the sequence in reverse. Implemented with QML
`SequentialAnimation`/`ParallelAnimation` over `Theme`-driven geometry.

### Hold-to-peek (decision)

- Hold a key → the **full frame slides in over windows** (overlay, zones
  unchanged, so no window resize); release → it slides away.
- Mechanism: KDE command shortcuts fire on *press* only. So the press runs
  `qs ipc -c lcars call frame peek`; the peek surface takes keyboard focus
  (`WlrKeyboardFocus.Exclusive`) and a QML key handler hides it when the
  held key/modifier is released. Fallback: tap to peek, auto-dismiss after a
  timeout or when the pointer leaves.
- ✅ S10: release of the held key is detected (no presses for already-held
  keys). Shortcut → panel focus takes ~0.3–0.6 s, so quick taps can miss the
  release → **fallbacks required:** auto-hide after ~4 s without a release,
  pressing the shortcut again hides, `Esc`/click hides.
- While peeking, the AUTOHIDE toggle is clickable — this is the way back to
  `full` from `hidden`.

### Fullscreen windows (decision)

- When the active window on a screen is fullscreen, that screen's frame
  switches to `hidden` temporarily (saved mode untouched) and restores on
  exit. Source: `TasksModel` `IsFullScreen` + `IsActive` roles filtered by
  screen (see *Window & desktop information on KWin*).
- ✅ S15: KWin draws the active fullscreen window **above** layer `Top`, so
  the frame is covered visually. Auto-hide is still useful to pause frame
  work (polling, animations) and drop the exclusive zone.

## Window & desktop information on KWin

**Finding:** KWin does **not** advertise `zwlr_foreign_toplevel_manager_v1`
(checked with `wayland-info`), so Quickshell's `ToplevelManager` won't see
windows. KWin advertises `org_kde_plasma_window_management` instead.

**Plan:** use Plasma's own QML module **`org.kde.taskmanager`**
(plasma-workspace 6.8.3, `/usr/lib64/qt6/qml/org/kde/taskmanager`), which
wraps that protocol and is what Plasma's task manager uses:

| Type                  | Gives us                                                       |
|-----------------------|----------------------------------------------------------------|
| `TasksModel`          | windows (tasks row, active window title), roles incl. `IsActive`, `IsFullScreen`, `VirtualDesktops`, `ScreenGeometry` |
| `VirtualDesktopInfo`  | desktops keypad (count, names, current — IDs are UUIDs)        |
| `ActivityInfo`        | current activity (filtering)                                   |
| `ScreencastingRequest`| live window thumbnails (task hover previews, later)            |

✅ S8: loads and works inside Quickshell outside plasmashell (6 windows
listed with title/app/active/fullscreen/geometry/desktop). `TasksModel` can
also act on windows (`requestActivate`, `requestToggleMaximized`, …).
**Switching desktops** isn't in `VirtualDesktopInfo` — use KWin D-Bus:
`org.kde.KWin /VirtualDesktopManager`, read-write property `current` (UUID),
`createDesktop`, `removeDesktop`, `setDesktopName` (via `busctl` in a
`Process`). This machine currently has **1** desktop.
Learning point: QML modules are just plugins on the import path — a
Quickshell config can reuse any installed Qt 6 QML module.

## Drop-down terminal (quake-style)

A terminal that slides down from under the top row, LCARS-framed, with the
**bottom frame** (elbow + tab row + single bar) as its lower edge. Mockup:
`mockups/ver02/dropdown-terminal.svg`.

### Feasibility — yes, with an embedded QML terminal

- **`qmltermwidget`** (Fedora package, the terminal engine behind
  cool-retro-term) is a QML plugin: Qt 6 build (against Qt 6.11, same as our
  Quickshell) installed to `/usr/lib64/qt6/qml/QMLTermWidget`, i.e. on the
  default QML import path, so Quickshell can `import QMLTermWidget`.
  It provides a terminal item + a session (pty running `$SHELL`) and ships
  color schemes; we'd add an LCARS scheme (slate/coral/blue on black).
  ✅ S9: works inside Quickshell (rendering, typing, `$SHELL`, correct
  rows/cols). API: `QMLTermWidget` + `QMLTermSession`
  (`startShellProgram`, `sendText`, `title`, `foregroundProcessName`, …).
- Because the terminal is *inside* our QML scene, the LCARS frame, tabs, and
  animation are ours to draw — no external window to wrangle.
- Rejected alternative: Yakuake or any terminal + a KWin script/window rule
  to position it. Works, but the frame would be a separate surface that can't
  be animated or styled together with the terminal.

### Decisions

- **Shortcut: `F12`** (Yakuake's traditional key), registered like the
  launcher via a hidden `lcars-terminal.desktop` with `X-KDE-Shortcuts=F12`.
  - Checked: `F12` is unbound in `~/.config/kglobalshortcutsrc` and no
    installed `.desktop` claims it; Yakuake isn't installed.
  - Trade-off: a global shortcut is grabbed before apps see it, so in-app
    `F12` (e.g. browser devtools) stops working; devtools remain on
    `Ctrl+Shift+I`.
  - `` Meta+` `` was considered and rejected: KWin uses it as the secondary
    shortcut of "Walk Through Windows of Current Application".
- **Shell:** `$SHELL` (login shell from the environment).
- **Height:** 50% of the primary screen's height by default (configurable,
  `terminal.heightRatio` in `config.json`).
- **Tabs: in v1.** New / close / select / rename; keyboard: `Ctrl+Shift+T`
  new, `Ctrl+Shift+W` close, `Ctrl+PgUp/PgDn` switch (inside the terminal
  window, handled by QML `Shortcut`s while it has focus). Tab label =
  index + `foregroundProcessName` while `hasActiveProcess` (✅ S9), else
  the shell name.

### Design

- **Window:** `PanelWindow` on the primary screen, anchored top/left/right,
  `WlrLayershell.layer: WlrLayer.Top` (above normal windows),
  `exclusiveZone: 0` (doesn't push windows), margins = top frame height and
  left column width so it drops out of the frame.
- **Keyboard:** `WlrLayershell.keyboardFocus` = `OnDemand` (or `Exclusive`
  while open) so it can take focus. ✅ S9/S10: `OnDemand` takes focus on
  click; `Exclusive` takes it on show.
- **Slide animation:** layer-shell surfaces can't be moved by the compositor
  like windows, so the window stays the full drop height and its *content*
  animates (`y` from `-height` to `0`, clipped, ~200 ms). An input `mask`
  (`Region`) follows the visible part so the uncovered area doesn't eat
  clicks; after sliding up, `visible: false` unmaps the surface.
  ✅ S11: smooth both ways **only if** `visible` is driven by a separate
  `mapped` flag cleared when the hide animation finishes (binding
  `visible: shown || anim.running` unmaps for one frame → jerky slide-out).
  (Alternative: animate the surface height — simpler, but resizes the
  buffer every frame.)
- **Toggle:** TERMINAL button in the top row, plus a global shortcut via the
  same `.desktop` + `X-KDE-Shortcuts` mechanism →
  `qs ipc -c lcars call terminal toggle` (`IpcHandler { target: "terminal" }`).
- **Tabs:** several terminal items in a `StackLayout`; the tab row in the
  bottom frame selects them (`+ NEW`, `SPLIT`/`PIN` later).
- **Sessions survive hiding** (hiding only unmaps the window; the pty keeps
  running).

### Learning note: live reload vs. long-lived processes

Quickshell's live reload rebuilds the QML tree — which would kill every
terminal pty on each save. Options: (a) accept it while developing;
(b) run the terminal as a **separate config/instance** (`qs -c lcars-term`,
its own unit) so reloading the main shell leaves terminals alone;
(c) explore Quickshell's reload-persistence helpers. Leaning (b). **(verify)**

## Component library (`shell/lcars/`)

| Component       | Purpose                                                        |
|-----------------|----------------------------------------------------------------|
| `Theme.qml`     | Singleton: colors, font family, bar thickness, gaps, radii     |
| `Elbow.qml`     | L-shaped corner (`Shape`/`PathArc`); corner, arm widths, radius |
| `Pill.qml`      | Block with optional rounded left/right caps + label           |
| `Button.qml`    | Interactive `Box`/`Pill`: normal/hover/pressed/active/primary/disabled |
| `Bar.qml`       | Row/column of segments with gaps; stretchable fillers         |
| `FrameEdge.qml` | Elbow + single segmented bar + content row slot + hairline; `edge: top/bottom`, optional elbow (pill caps on secondary screens) |
| `Box.qml`       | Outlined / filled box with right-aligned label (alert variant)|
| `Hairline.qml`  | Thin frame line with rounded inner corner + scroll mark       |
| `Keypad.qml`    | Grid of small outlined buttons (desktops, quick actions)      |
| `Readout.qml`   | Label + value pair, optional code number (phase 4)            |
| `Gauge.qml`     | Segmented horizontal bar gauge (phase 4)                      |

## Phases

### Phase 1 — Foundations
- Repo layout, `shell.qml` entry, `Theme` singleton.
- Components: `Elbow`, `Pill`, `Box`, `Button`, `Bar`, `FrameEdge`,
  `Hairline`, `Keypad`.
- Dev gallery window showing every component.
- Session files + `install-`/`remove-`/`status-lcars_shell.sh`; LCARS
  session installed.

### Phase 2 — Frame
- Config loading (`config.json`), `Theme` metrics × `uiScale`, per-screen overrides.
- Primary screen: full frame (top bar + sidebar + bottom bar, elbows);
  other screens: top + bottom bars with pill caps. Exclusive zones reserve space.
- Wallpaper `PanelWindow` (background layer): manifest, fetch script,
  credit readout, rotation; starfield shader fallback.
- Auto-hide core: `full`/`rails`/`hidden` modes, AUTOHIDE toggle, IPC
  `frame setMode`, zone-after-animation ordering (simple slide first).

### Phase 3 — Clock / stardate
- Time, date, and a stardate.
- **Decision:** stardate = the real date formatted `YYYY.MM.DD`
  (e.g. `2026.11.25`), shown under a `STARDATE` label in coral. Implemented
  with `Qt.formatDateTime(clock.date, "yyyy.MM.dd")` driven by Quickshell's
  `SystemClock` (precision: minutes is enough for the stardate; seconds for
  the clock).

### Phase 4 — System readouts
- `Readout`, `Gauge` components.
- **Decision:** sidebar blocks show both a segmented meter and the numeric
  value (as in `desktop-frame.svg`).
- CPU, memory (`/proc/stat`, `/proc/meminfo` via `FileView`),
  battery (`UPower`), network status.

### Phase 5 — Media / audio
- Volume + mute via `Quickshell.Services.Pipewire`; volume OSD.
- Now-playing + transport controls via `Quickshell.Services.Mpris`.

### Phase 6 — Notifications, app launcher, drop-down terminal
- `NotificationServer` with LCARS popups and a history panel.
- App launcher overlay over `DesktopEntries` with fuzzy search, toggled via
  the launcher shortcut (see *Launcher shortcut*). Quickshell's
  `GlobalShortcut` is Hyprland-only, hence the `qs ipc` route on KWin.
- Drop-down terminal via `qmltermwidget` (dependency: `dnf install
  qmltermwidget`), LCARS color scheme, slide animation, tabs, `F12`
  toggle, 50% height, `$SHELL`.

### Phase 7 — Desktop completeness
- Task list + active window + desktops keypad via `org.kde.taskmanager`
  (`TasksModel`, `VirtualDesktopInfo`), system tray, session menu
  (logout/reboot/shutdown), red-alert mode.
- Auto-hide polish: LCARS retract animation, hold-to-peek, fullscreen
  auto-hide.

## Repo layout (proposed)

```
my_quickshell/
├── PLAN.md
├── install-lcars_shell.sh
├── remove-lcars_shell.sh
├── status-lcars_shell.sh
├── dev-nested.sh       # nested KWin + own D-Bus for dev (size/outputs/scale flags)
├── mockups/            # SVG design references, one folder per iteration
│   ├── ver01/
│   ├── ver02/
│   └── ver03/          # current
├── spikes/             # Phase 0 experiments, one folder each + README result
├── wallpapers/
│   ├── *.jpg           # full-resolution originals (downloaded)
│   ├── wallpapers.json # manifest: id, title, shortTitle, credit, source, size, shape
│   ├── fetch.sh        # re-download originals from the manifest
│   └── prescale.sh     # screen-sized copies into ~/.cache/lcars/wallpapers
├── shell/
│   ├── shell.qml
│   ├── lcars/          # reusable components + Theme
│   ├── dev/            # component gallery and other dev-only windows
│   ├── modules/        # frame, clock, stats, media
│   └── services/       # data providers (SystemStats, Stardate, ...)
└── session/
    ├── lcars.desktop
    ├── plasma-plasmashell-lcars.conf
    ├── lcars-shell.service      # session-path placeholder filled in by install
    ├── lcars-launcher.desktop
    └── lcars-terminal.desktop
```

## Phase 0 — Verification spikes

Tiny throwaway experiments that turn each **(verify)** into a fact before we
build on it. Each spike lives in `spikes/NN-name/` with a `README.md`
recording: question, how we tested, result, decision. Spikes are kept as
learning notes; nothing in them is imported by the real shell.

### Already answered (read-only checks, 2026-11-25)

| Question | Result |
|---|---|
| Does `qs list` exist (for the status script)? | ✅ yes — `log`, `list`, `kill`, `ipc` subcommands |
| Are `JsonAdapter`, `FileView`, `IpcHandler`, `WlrKeyboardFocus`, `NotificationServer`, `SystemTray`, `DesktopEntries`, `SystemClock` in 0.2.1? | ✅ present in the binary (behaviour still to test) |
| Is there a Quickshell networking module? | ✅ `Quickshell.Networking` exists (API to check → S14) |
| Is `qmltermwidget` installed? | ❌ not yet — S9 needs `sudo dnf install qmltermwidget` |
| Plasma targets | `plasmashell` is `WantedBy=plasma-core.target`; `plasma-workspace.target` pulls kglobalaccel, polkit agent, powerdevil, … |

### Results (2026-11-25, no-logout spikes)

| # | Result | Key finding |
|---|---|---|
| S5 | ✅ | `.desktop` + `X-KDE-Shortcuts` auto-registers; launches as `app-…@uuid.service`; `Exec` cached until remove/re-add |
| S6 | ✅ | reload through symlink ~0.5 s; use `console.info` |
| S7 | ✅ | `JsonAdapter` live config + `writeAdapter()` state; bad JSON safe |
| S8 | ✅ | `org.kde.taskmanager` works; desktop switch via KWin D-Bus `current` |
| S9 | ✅ | `QMLTermWidget` works incl. typing; `foregroundProcessName` for tabs |
| S10 | ✅ | key release detected; 0.3–0.6 s trigger latency → fallbacks |
| S11 | ✅ | smooth after `mapped`-flag fix; input mask passes clicks |
| S12 | ✅ | maximized windows resize ~10 ms after zone change, one step |
| S13 | ✅ | nested KWin + `dbus-run-session` = own notification server; also `--output-count`/`--scale` |
| S14 | ⚠️ | `Quickshell.Networking` doesn't list wired devices → `/proc/net/dev` + `nmcli` |
| S15 | ✅ | fullscreen windows cover layer `Top` |
| S1–S4 | ⏳ | session spike (needs logout) |

Details: `spikes/NN-*/README.md`.

### Spikes

Order: current-session spikes first, then nested KWin, then the
log-out/log-in session spike last (it's the only disruptive one).

| # | Question | Method | Pass | Fallback |
|---|---|---|---|---|
| S5 | Does `X-KDE-Shortcuts` in a user `.desktop` register a global shortcut? | `spike-shortcut.desktop` (`Exec=notify-send S5`, `X-KDE-Shortcuts=Meta+Ctrl+F11`) → `kbuildsycoca6` → press it; inspect `kglobalshortcutsrc [services]` | notification appears without touching System Settings | add the binding via System Settings / `kwriteconfig6` in the installer |
| S6 | Does live reload work through the config symlink? | `~/.config/quickshell/lcars-spike` → `spikes/06…/shell`; `qs -c lcars-spike`; edit a file | log shows reload, UI updates | use `qs -p <real path>` in dev |
| S7 | `FileView` + `JsonAdapter`: live read of config, write of state? | bind a label to a JSON key; edit the file externally; call `writeAdapter()` to a state file | label updates on save; state file written | `Process` + `jq`, or manual `JSON.parse` |
| S8 | Does `org.kde.taskmanager` work inside Quickshell? | `TasksModel` list (title, `IsActive`, `IsFullScreen`, screen); `VirtualDesktopInfo` count/current + switch | live list matches open windows; switching works | KWin scripting + D-Bus bridge |
| S9 | Does `QMLTermWidget` load in Quickshell? | install pkg; terminal in a `FloatingWindow`; type, run `htop`; read qmltypes for item/session/props | usable terminal, API names recorded | run Konsole/foot positioned by a KWin script |
| S10 | Layer-shell keyboard focus on KWin + key-release detection | `PanelWindow` with `OnDemand` then `Exclusive`; show via `qs ipc` from a shortcut; log key press/release while the key is held | keys received; release of the held key detected | tap-to-peek with timeout |
| S11 | Slide animation + input `mask` | full-height panel, content slides; `Region` mask follows; click through the uncovered area | smooth (no visible stutter); clicks pass through | animate surface height instead |
| S12 | Exclusive zone → maximized windows resize once | bar with `exclusiveZone` toggled 60↔0 via ipc; maximized Konsole | window resizes on each toggle, no flicker loop | — (core assumption; rethink auto-hide) |
| S15 | Does KWin stack fullscreen windows above layer `Top`? | S12 bar + fullscreen video | note result → fullscreen auto-hide needed for visuals or just for CPU | — |
| S14 | `Quickshell.Networking` API | read its types; show active connection + rates | enough for the NET readout | `/proc/net/dev` + `nmcli` |
| S13 | Nested KWin dev loop | `dbus-run-session kwin_wayland --windowed --exit-with-session "qs -c lcars-spike"`; try `NotificationServer` there + `notify-send` into that bus | shell runs nested; owns `org.freedesktop.Notifications` on the nested bus | stop plasmashell temporarily while testing |
| S1–S4 | **Session spike** (log out/in): session dir, `DESKTOP_SESSION`, plasmashell drop-in, unit ordering | `sudo -A` install `lcars-spike.desktop` in `/usr/local/share/wayland-sessions`; drop-in + `lcars-spike.service` running a hello-bar config; log in; check `systemctl --user show-environment`, plasmashell absent, bar present, `systemd-analyze --user critical-chain`; log back into Plasma and confirm it's untouched | session listed; var = lcars path then reverts; plasmashell suppressed only there; bar starts with `WAYLAND_DISPLAY` | `/usr/share` dir; wrapper `Exec` with `LCARS_SESSION=1`; different `After=` |

Escape hatch during S1–S4: `Ctrl+Alt+T` (Konsole via kglobalaccel) still
works with no shell; or switch to a TTY and run
`systemctl --user disable lcars-spike` / remove the drop-in.

## Spec checklist (before implementation)

### A. Before Phase 1
- [x] **Phase 0 — verification spikes** defined (see *Phase 0*); run them.
- [x] **Dev loop for exclusive D-Bus names** — decided: nested KWin
      (`dbus-run-session -- kwin_wayland --width … --height …
      --exit-with-session <script>`; no `--windowed` in KWin 6) via a
      `dev-nested.sh` helper (S13).
- [ ] **Version control** — `git init`; wallpapers via Git LFS or
      `.gitignore` + `fetch.sh`.
- [ ] **Theme metrics table** — concrete base sizes/fonts from the mockups.
- [ ] **Config schema + state split** — full `config.json` with defaults;
      shell-written state in `~/.local/state/lcars/state.json`.
- [ ] **Terminal as separate instance** (`lcars-term`) — decide.

### B. Before the phase that needs it
- [ ] Interaction spec per frame element (clicks, wheel, right-click).
- [ ] Desktops keypad: show the real desktops (+ create) vs fixed N
      (this machine has 1 desktop).
- [ ] Popup/menu style + mockup (tray menus, session menu, calendar, volume).
- [ ] Notifications spec (placement, timeout, stacking, urgency, actions,
      history, DND).
- [ ] App launching via `systemd-run --user --scope` so apps survive shell
      restarts.
- [ ] OSD for volume/brightness (plasmashell's `org.kde.osdService` is gone).
- [x] Network data source — `/proc/net/dev` rates + `nmcli`/`/sys` state (S14).
- [ ] Red-alert mode definition.
- [ ] Desktop surface (right-click menu?).
- [ ] Crash safety / escape hatch.
- [ ] Global shortcut table.
- [ ] Performance budgets (poll intervals, idle CPU).

## Open questions

- Frame chrome at 1080p (ver02) is ~72 px top + ~76 px bottom + 160 px left.
- Launcher shortcut key (Meta alone is claimed by Plasma defaults).
- Does anything in KWin/Plasma break without plasmashell (activities, desktop
  layer, KRunner D-Bus users)? **(verify)**

- Hold-to-peek key (must be a normal key combo, e.g. `Meta+Z`; Meta alone
  is reserved by Plasma).

## Learning topics (to discuss as we go)

- **Session startup:** login manager → `wayland-sessions/*.desktop` →
  `startplasma-wayland` → systemd user targets (`plasma-workspace.target`,
  `graphical-session.target`) → units.
- **systemd user units:** drop-ins, `Condition*` vs `ExecCondition`,
  `PartOf`/`WantedBy`, user environment import.
- **Wayland/KWin:** layer-shell (layers, anchors, exclusive zones, keyboard
  focus modes), work area and why exclusive zones resize maximized windows,
  why clients can't position themselves, KWin protocol support vs
  Hyprland/Sway (no wlr-foreign-toplevel → `org.kde.taskmanager`).
- **Quickshell:** `ShellRoot`, `PanelWindow`/`FloatingWindow`, `Variants`
  per screen, singletons, `Process`/`FileView`, service modules, `IpcHandler`,
  live reload.
- **QML:** property bindings, components and modules (`qmldir`), `Shape`
  paths for LCARS geometry.
