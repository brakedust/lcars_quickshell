# LCARS Quickshell — Plan

An LCARS-inspired (Picard / Lower Decks era) desktop shell built with
[Quickshell](https://quickshell.org), run as a separate KDE login session that
replaces `plasmashell` while keeping KWin and the rest of Plasma's services.

## Environment

- Fedora, KDE Plasma 6.8.3, KWin Wayland, Plasma Login Manager
- Quickshell 0.2.1 (`qs` / `quickshell`)
- Font: Antonio (variable weight) in `~/.local/share/fonts`
- Displays today: one output, `DP-3` 1920×1080 @ scale 1 (KScreen priority 1)

## Progress

**Keep this table current:** update it (and the phase's own *Status* line)
whenever work lands, is deferred, or is reordered.

Last updated: 2026-12-03.

| Item | Status | Commit | Details |
|---|---|---|---|
| Planning, mockups ver01–ver03, wallpapers | ✅ done | `89b765c`, `6941101` | *Visual language*, *Backgrounds* |
| Phase 0 — verification spikes S1–S16 | ✅ done | `d67ec58`, `169b56a` | *Phase 0 — Verification spikes* |
| Phase 1 — Foundations (components, gallery, install scripts, splash) | ✅ done | `188f105` | *Phases → Phase 1* |
| Phase 2 — Frame (per-screen frame, wallpapers, config/state, auto-hide modes) | ✅ done | `9da1fb0` | *Phases → Phase 2* |
| Phase 3 — Clock / stardate (top-left elbow) | ✅ done | `b9b4578` | *Phases → Phase 3* |
| Notifications (minimal) — pulled forward from Phase 6 | ✅ done | `ff80a1c` | *Phases → Notifications (minimal)* |
| Phase 6a — App launcher + window switcher + task row | ✅ done | `5a48765` | *Phases → Phase 6* |
| Phase 4 — System readouts | ✅ done | `3321bb2` | Readouts + GPU/CPU TEMP/DISK + monitor picker built and checked live; PWR battery path untested (no battery) |
| Phase 5 — Media / audio | 🟡 in progress | `caeae9c` | Top-panel transport + volume/mute built; needs live check |
| Phase 6b — Drop-down terminal (tmux) | ⬜ todo | — | |
| Phase 6c — Notifications: history, DND, grouping | ⬜ todo | — | |
| Phase 7 — Desktop completeness (tasks, keypad, tray, retract anim, peek) | ▶ in progress | — | System tray host implemented; desktop keypad, red-alert mode and remaining auto-hide polish remain. |

Legend: ✅ done · ▶ in progress / next · ⏸ deferred · ⬜ todo.

## Working agreement

- **Planning mode:** this document is developed through discussion; no
  implementation until explicitly started.
- **Track completion here:** the *Progress* table above is the source of
  truth for what's done; each phase section carries a dated *Status* line.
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
is running without a custom flag. ✅ S1–S4: set from the chosen session
file's path in the process, the systemd user manager and ksmserver, and it
switches on every login (the user manager restarts per login). No wrapper
needed.

1. **Session entry** — `/usr/local/share/wayland-sessions/lcars.desktop`
   (✅ S1: Plasma Login Manager lists `/usr/local/share` sessions)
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
   After=plasma-ksmserver.service         # same slot as plasmashell (✅ S4)
   ConditionEnvironment=DESKTOP_SESSION=/usr/local/share/wayland-sessions/lcars.desktop

   [Service]
   ExecStart=/usr/bin/qs -c lcars
   Restart=on-failure

   [Install]
   WantedBy=plasma-core.target
   ```
   - No `-d`: systemd owns the process (`Type=simple`).
   - Inherits `WAYLAND_DISPLAY` etc. because `startplasma-wayland` imports the
     session environment into the systemd user manager.
4. **Install/remove/status scripts** — see *Scripts* below.
5. **Fallback** — the regular "Plasma" entry stays in the login screen; from a
   TTY, `systemctl --user restart lcars-shell` or log out.

### Scripts (repo root)

All three: idempotent, `--dry-run` prints every action without doing it,
sudo only for the system-level step, clear summary at the end.
`sudo -A` only when `SUDO_ASKPASS` is set (e.g. when an agent/GUI runs the
script); otherwise plain `sudo`, which prompts in the terminal — `sudo -A`
without an askpass helper fails with "no askpass program specified"
(found in the S1–S4 spike).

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
1. Preflight: `quickshell`, `qmltermwidget`, `tmux`, `plasma-workspace`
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
   the session file's path. ✅ S1: Plasma Login Manager scans
   `/usr/local/share/wayland-sessions`.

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
Name=LCARS Application Access
Exec=/usr/bin/qs ipc -c lcars call launcher toggle
NoDisplay=true
X-KDE-Shortcuts=Meta+Space
```

Templates: `session/lcars-launcher.desktop` (Meta+Space) and
`session/lcars-switcher.desktop` (Meta+X), and `session/lcars-frame.desktop`
(Meta+Shift+L, left panel hide/show); the installer renders `@QS@`,
installs them and runs `kbuildsycoca6`. Check registration without touching
`kglobalshortcutsrc` (defaults live in kglobalaccel's memory):
`busctl --user --auto-start=no call org.kde.kglobalaccel /component/lcars_launcher_desktop org.kde.kglobalaccel.Component allShortcutInfos`.

- Handled in the shell by an `IpcHandler { target: "launcher" }`.
- Also active in the normal Plasma session (no-op without a running `lcars`
  instance; useful for dev).
- ✅ kglobalaccel registers it automatically after `kbuildsycoca6` and
  launches it as a transient `app-<name>@<uuid>.service` (S5, S10).
  ⚠️ The `Exec` line is cached: to change it, remove the file +
  `kbuildsycoca6`, then re-add + `kbuildsycoca6`. Keep `Exec` free of
  `.desktop` escapes (`\"` is invalid).

### Splash screen (found in S1–S4)

Without plasmashell, ksplash waits ~30 s for the "desktop" stage before
giving up. The shell must call `org.kde.KSplash.setStage("desktop")` on
`/KSplash` once its frame is shown (only if `org.kde.KSplash` is already
owned, to avoid activating it), or the session disables the splash. Phase 1.

### Things plasmashell provides that we must replace

| plasmashell feature        | LCARS replacement (phase)                        |
|----------------------------|--------------------------------------------------|
| Panels / task manager      | Frame + task list (2, 7)                         |
| Wallpaper / desktop layer  | Background `PanelWindow` (2)                     |
| Notifications server       | ✅ minimal server + LCARS popups (pulled forward from 6 — see *Notifications (minimal)*); full design in 6 |
| Kickoff / KRunner launcher | LCARS app launcher (`DesktopEntries`) (6)        |
| System tray / StatusNotifier | `SystemTray` (7)                               |
| OSDs (volume/brightness)   | LCARS OSD (5)                                    |
| Lock screen                | kscreenlocker still works (KWin); optional LCARS `WlSessionLock` later |

## Visual language (Picard era)

**Reference:** the "LCARS Picard" web template style (thelcars.com) — muted,
slate-dominant, refined. We approximate the *aesthetic* only: no template
code, and no Starfleet/Federation logos or other trademarks.

### Terminology (decision, 2026-11-26)

| Term | Meaning | Code |
|---|---|---|
| **frame** | Everything LCARS draws around the application (content) area: rails, panels and elbows, on every edge. | `modules/Frame.qml` |
| **rail** | The thin (`panel.railThickness`, default 14 px) segmented coloured strip along a screen edge — the same thing on the top, bottom and left edges. | `lcars/Rail.qml`; `Theme.railThickness`; `LeftColumn.qml` (left rail) |
| **LCARS panel** (or just **panel**) | The area next to a rail that holds content (buttons, readouts, tasks). Top panel: media controls, session button. Bottom panel: running-application buttons. Left panel: system monitors. | `FrameEdge` content slot; `modules/LeftColumn.qml` |
| **applet** | A self-contained group of controls inside a panel: media controls, session button, task row, the screen-info label (top panel, primary screen). Content plus `appletMargin` on each side. Not the picker/gallery windows — those are *tool windows*. | `lcars/Applet.qml`; `Theme.appletMargin` |
| **applet segment** | The rail segment drawn over one applet, exactly as wide as the applet (so it overhangs the content by `appletMargin`). The rail pieces between applets are **filler segments**. | `Rail.spans` / `Rail.pieces` |
| **elbow** | The L-shaped corner joining two rails/panels. | `lcars/Elbow.qml` |
| **frame edge** | One top or bottom side of the frame: elbow + rail + panel + hairline. | `lcars/FrameEdge.qml` |
| **left column** | The left side of the primary screen's frame: the **left rail** (vertical segments, `leftRailWidth`) beside the **left panel**, `columnWidth` wide in total (= the elbow's vertical arm). The AUTOHIDE button spans both. | `modules/LeftColumn.qml` |
| **Rails mode** | Frame mode where only the rails (and small elbows) remain; the panels are hidden. `full` = rails + panels, `hidden` = nothing. | `modules/Frame.qml` (`collapse`), `lcars/FrameEdge.qml`, `modules/LeftColumn.qml` |

Words *not* to use for these: "bar" (old name of the rail — it still appears
in older notes below, the `PlaceholderBar` file and the mockup SVGs), "row"
for a whole panel (a **row** is one line of controls inside a panel,
`Theme.rowHeight`), "strip" for the left rail. KDE's "task bar"/"top bar"
as used for Plasma is unchanged. Config key: `panel.buttonRadius`
(was `bar.buttonRadius`).

**Applets and the rail (as built, 2026-11-26).** On the primary screen's top and
bottom edges the rail follows the panel's applets:

- Put content in `Applet { … }` inside a `FrameEdge`. The applet is
  `holder.implicitWidth + 2 × appletMargin` wide (8 px base), height = the panel
  row, optional `segmentColor` (default `slate300`). A child may use
  `Layout.fillWidth`.
- A `Rail` in **applet mode** (`appletPanel: <sibling panel>`) collects the
  panel's visible applets (`Rail.applets`, children with `isApplet`) and turns
  them into `spans` `{ start, length, color }` in its own coordinates. Bindings
  track the applets' position, size and visibility, so segments move and resize
  live (e.g. the bottom task segment grows with each window). `FrameEdge` and
  `LeftColumn` both just set `appletPanel`.
- `Rail` (applet mode) draws one `Pill` per applet at its exact position, a
  `fillerColor` (`slate700`) segment in each gap ≥ 8 px (never narrower), and
  closes the rail with a right-capped filler — or stretches the last applet
  segment to the end when there's < 14 px left. Spans are clipped to the rail,
  so an applet that starts under the elbow's arm gets a segment from the
  elbow's end.
- The panel starts and ends `appletMargin` further out when applets are
  present, so applet *content* stays where it was; only the segment overhangs.
- Edges without applets (secondary screens, overlays, Rails mode) keep the
  standard decorative `segments`. Secondary screens' applets are not done yet
  (the leading pill-cap segment would be the first applet segment).
- `TaskRow` reports `implicitWidth = count × 190 + gaps` (no longer
  `fillWidth`), so its applet segment hugs the buttons and shrinks when space
  runs out; `Applet` is hidden when there are no tasks.
- **Left column** uses the same mechanism with a `vertical` rail
  (`leftRailWidth` wide, x = 0) beside the left panel (a `ColumnLayout` offset
  by `leftRailWidth + gap`). Its applets are `Applet { vertical: true }`:
  the **monitors** applet (white segment), **AUTOHIDE** and the keypad area
  (`slate700`). AUTOHIDE has `margin: 0` and a transparent segment — the button
  spans rail + panel, so the rail leaves a hole there. A vertical applet's
  margin is along the rail's axis, so the monitors applet is `2 × appletMargin`
  taller than its content. Vertical rails have no caps. The AUTOHIDE button is
  drawn outside the panel's clip (it spans the rail), at its placeholder
  applet's position, so the Rails-mode blue segment *is* the same button.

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

- **Frame edge (decision: single rail, no split band):** an elbow whose
  horizontal arm continues as **one** segmented rail along the screen edge;
  next to it a **panel** (label/value pairs, boxes) and a hairline
  separating it from the application area. Top and bottom edges are mirror
  images (top-left elbow ↔ bottom-left elbow). The "split band" from ver01
  was rejected.
- **Outlined boxes** (1.5 px `slate700`, red for alerts) with right-aligned
  labels; **filled panels** (`slate900`) for readouts.
- **Hairline frames** (1.5 px `hairline`) with a rounded inner corner around
  content regions; optional small `slate900` "scroll mark" on the left edge.
- **Left rail** segments (`white` / `slate300` / `slate700`) beside the left panel's groups.
- **Keypad grids** of small outlined buttons (desktops, quick actions).
- **Segmented meters**: `blue` lit, `slate700` unlit, `red` past threshold.
- Typography: Antonio, uppercase. Coral headlines, blue titles, blueDim
  subtitles, slate body; decorative numeric codes (`03-9168`).
- Button states: normal (outline) · hover (`slate900` fill, `slate300`
  outline) · pressed (`white` fill) · active (`slate100` fill) · primary
  (`slate500` fill) · disabled (`slate900` outline/text).
- Motion: subtle; blinking indicators, smooth value transitions.

### Theme metrics (decision, 2026-11-26)

Base values in logical px at `uiScale` 1.0 (from the ver03 mockups). Every
size = base × `uiScale` (× per-screen override). Physical sizes are rounded
to whole px (except `borderWidth`); floors keep small scales usable
(fonts ≥ 10, rail ≥ 8).

| Token | Base | Used for |
|---|---|---|
| `railThickness` | 14 (config `panel.railThickness`, 6…30) | every rail (top, bottom, left in Rails mode) |
| `rowHeight` | 40 | one row of controls in a panel: buttons, task boxes |
| `railGap` | 10 | rail → panel content; top frame = 14 + 10 + 40 + 8 = 72 |
| `columnWidth` | 150 | left column = left rail + left panel (elbow vertical arm) |
| `gap` | 6 | between segments, boxes, panels |
| `elbowOuterRadius` / `elbowInnerRadius` | 32 / 14 | full-frame corners |
| rail radii | 20, 8 | Rails mode elbows |
| `pillRadius` | ½ height | caps on secondary screens |
| `borderWidth` | 1.5 | box outlines, hairlines |
| `leftRailWidth` | = `railThickness` (14) | the left rail, in every mode (and in overlays) |
| `readoutHeight` | 62 | CPU/MEM/PWR/NET panels |
| `keypadCell` | 58 × 28 | desktops keypad |
| `meterCell` | 9 × 10, gap 3 | segmented meters |
| fonts | `micro` 11 · `label` 12 · `body` 16 · `item` 18 · `value` 22 · `headline` 26 · `display` 40 | codes · row labels · body · buttons/tasks · readout values · clock/stardate · launcher search |
| font families | Antonio (UI), DejaVu Sans Mono (terminal) | |
| motion | `fast` 150 ms · `normal` 220 ms · `retract` 340 ms · easing OutCubic | hover · slides · auto-hide |

### Mockups (`mockups/verNN/`)

Hand-drawn SVGs used as the design reference; open in a browser or Inkscape.
Each design iteration gets a new `verNN/` folder (never overwrite an old one).
**Current: `ver03`.**

- `ver01/` — first Picard-style pass (upper panel + split band). Superseded.
- `ver02/`
  - `desktop-frame.svg` — primary 1920×1080. Top: elbow + single rail + top
    panel (stardate · active window · TERMINAL toggle · date/clock · tray).
    Left column: CPU/MEM/PWR/NET readouts (meter + number), desktops keypad,
    alert, codes. Bottom: ACCESS elbow (launcher) + panel (tasks, now-playing,
    transport, volume, session) + single rail. Notification popup. Dim
    wallpaper credit bottom-right of the application area.
  - `dropdown-terminal.svg` — the primary frame with the drop-down terminal
    open (see *Drop-down terminal*).
  - `secondary-screen.svg` — 2560×1080 (21:9): top panel + rail and bottom panel +
    rail with pill caps; no left column.
  - `launcher.svg` — app launcher overlay (single-bar top edge).
  - `components.svg` — building blocks incl. the frame edge, states, palette.
- `ver03/` — ver02 + auto-hide:
  - `desktop-frame.svg` — adds the **AUTOHIDE** toggle box in the left column.
  - `autohide-rails.svg` — Rails mode: 14 px rails + 14 px left rail with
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
  stretch fillers (the `Rail` filler), so the frame adapts to 16:9, 16:10,
  21:9, 32:9 and portrait. Content that doesn't fit drops lower-priority
  segments (decorative fillers/codes first) rather than overflowing.
- Radii scale with the rail thickness so elbows keep their proportions.

### Configuration file

**Schema (decision, Phase 2)** — `$XDG_CONFIG_HOME/lcars/config.json`, read
by `shell/services/Config.qml`; every key is optional (defaults below):

```json
{
  "uiScale": 1.0,                       // multiplies every Theme metric
  "primaryScreen": "",                  // output name, e.g. "DP-3"; "" = first screen
  "screens": { "HDMI-A-1": { "wallpaper": "weic2207a" } },   // per-output pins
  "wallpaper": { "mode": "rotate",      // rotate | fixed | starfield
                 "intervalMin": 30, "fixed": "" },
  "autohide": { "animateWindows": true,  // maximized windows follow the animation
                "retractMs": 300,        // ms per part of the hide animation
                "zoneIntervalMs": 33,    // how often windows are resized while animating (min 16)
                "appletPeek": true,      // click a rail applet to slide it out while hidden
                "reveal": "click" },     // hidden applet opens on: click | hover
  "terminal": { "heightRatio": 0.5 },    // Phase 6
  "panel": { "buttonRadius": 5,         // panel button corner radius (logical px)
             "appletMargin": 8,         // rail overhang past each applet (logical px, 0…20)
             "railThickness": 14,       // thickness of every rail (logical px, 6…30)
             "topHandleWidth": 40 },    // width of the top and bottom hide handles (blue blocks at the rail's right end, px, 4…60)
  "launcher": { "style": "classic" },   // Meta+Space launcher: classic | lcars
  "fonts": { "micro": 11, "label": 12, "body": 16, "item": 18,   // font sizes (logical px,
             "value": 22, "headline": 26, "display": 40 }        // 8…72, before uiScale)
}
```

Shell-written state — `$XDG_STATE_HOME/lcars/state.json`:
`{ "leftHidden": false, "topHidden": false, "bottomHidden": false }` (per-panel; survives restarts).

- Deferred: per-screen `uiScale` (needs a per-screen Theme instance; the
  `Theme` singleton is global). Revisit when a second monitor is attached.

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

### LCARS Configuration tool window (first pass built)

A tool window like the Monitors picker and the Gallery (`shell/modules/ConfigWindow.qml`,
opened from the launcher's **LCARS** group, plus `qs ipc -c lcars call config toggle`).
Settings are changed with live feedback instead of editing `config.json`.

**Write rule (decided: option A)** — the tool writes `config.json` itself through
the setters in `Config.qml`. A change rewrites the whole file, so keys outside
the schema are dropped. Hand edits still work through `watchChanges`.

Built in the first pass:

- ✅ **Hide animation speed** — `autohide.retractMs` (ms per part, default 300).
  Each panel hides on its own; the left column and the top/bottom edges are
  independent toggles (see the per-panel hiding note below).
- ✅ **Window resize while hiding** — `autohide.animateWindows`; **zone update rate**
  — `autohide.zoneIntervalMs` (default 33 ms, min 16).
- ✅ **Applet peek** — `autohide.appletPeek`.
- ✅ **UI scale** (`uiScale`) and **primary screen** (`primaryScreen`).
- ✅ **Panel button corner radius** — `panel.buttonRadius`.
- ✅ **Wallpapers** — mode (rotate | fixed | starfield), `wallpaper.intervalMin`,
  `wallpaper.fixed`.

Still to do (add to this list as ideas come up):

- **Applet margin** (`Theme.appletMargin`, now 8 px).
- **Per-screen overrides** of wallpaper and uiScale (`screens`), once a second
  monitor is in use.
- **Monitors** — fold the existing picker in (which monitors, their order,
  thresholds for the red alert state, update interval of `SystemStats`).
- **Terminal** (Phase 6b) — drop-down height ratio, shortcut, tab behaviour.
- **Notifications** (Phase 6c) — popup position/duration, do-not-disturb.
- **Applet segment colours** per applet.

### Multi-monitor

- **Primary screen:** full frame — top, left and bottom rails with their panels (elbows).
- **Other screens:** top + bottom rails and panels only; rails end in pill caps instead of
  elbows. **Decision:** upper panel shows clock/date/stardate, that screen's
  active window, and output name/resolution; bottom panel shows that screen's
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

**Downloaded** (2026-11-25) and **shrunk to ≤ 6 MB each** (54 MB total):
`./wallpapers/<id>.jpg`, long side capped at 7680 px, JPEG quality 80–90
(only as low as needed), metadata incl. embedded credit kept; the three files
already under 6 MB untouched. Every image still covers 4K (≥ 3840 px on the
short side for landscape crops, ≥ 4434 px wide for portrait).
`wallpapers/wallpapers.json` holds title, short title (credit readout),
credit, source URL, `size` (repo copy) and `originalSize`.

### Handling

- **Storage (decision):** downscaled copies (≤ 6 MB each, 54 MB total)
  live in the repo at `./wallpapers/` with the `wallpapers.json` manifest,
  small enough to commit to git directly. Full-resolution originals can be
  re-fetched from the archive pages (`fetch.sh`).
- **Pre-scaling:** decoding even a repo copy (7680×7363) costs ~220 MB of
  RAM (4 bytes/pixel), so a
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
- **Rails mode:** the frame collapses to the rails (top, bottom, left) and
  thin elbows; the panels are hidden (exclusive zones 20/20/20). The rail
  segments are **exactly the full-mode ones** — they never move. The blue rail
  segment is the AUTOHIDE button; clicking it returns to `full`.
- **Peek (Rails mode):** clicking an applet segment on a rail slides that
  applet out over the application area (no window resize). One at a time;
  closed by clicking the same segment, clicking anywhere else, or `Esc`;
  clicking another segment swaps. Segments light up (`slate100`) on hover.
- **Hidden mode:** no frame surfaces visible; exclusive zones 0.
- Per-panel hiding (superseded): each panel hides on its own and keeps its rail.
  Meta+Shift+L left panel, Meta+Shift+T top panel, Meta+Shift+B bottom panel.
- Also scriptable: `qs ipc -c lcars call frame toggleLeft|toggleTop|toggleBottom`.

### How windows "zoom to fill"

- KWin computes the *work area* (used by maximize and quick-tiling) from
  layer-shell **exclusive zones**. Shrinking the frame's zones makes
  maximized/tiled windows grow automatically; restoring them shrinks
  windows back. No window code needed.
- Floating windows keep their geometry (KWin doesn't move them).
- **Zones follow the animation (default) or change once:** by default the
  zones are animated with the frame so windows grow/shrink smoothly, at the cost
  of every maximized client re-laying out each frame. With
  `autohide.animateWindows: false` the zone changes once instead: on hide the
  frame animates out, *then* the zone drops; on show the zone is restored
  *first*, then the frame animates in.

### LCARS retract animation (as built, 2026-11-26)

The frame transition has two parts so that windows change size along one axis
at a time: the **left column** (`Frame.leftLevel`) animates first, then the
**top and bottom edges** together (`Frame.edgeLevel`). Revealing runs the
reverse (edges first, then the left column). Each level goes 0 → 1 → 2 for
`full` → `rails` → `hidden` (`Config.retractMs` = 300 ms per step and per part,
`OutCubic`: fast start, soft landing); `collapse = min(level, 1)` and
`away = level − 1` drive the visuals of its part, so a mode change is
continuous and can be interrupted/reversed (a screen without a left column
skips that part). Nothing changes size — the rails stay put:

1. **Elbows morph** into their thin form: the vertical arm narrows
   (`columnWidth` 150 → 14), radii shrink (R 32 → 20, r 14 → 8), and the
   caption/label/stardate fade out in the first half. The horizontal arm
   keeps its length, so the rail doesn't move, and the vertical arm keeps its
   length too, so it still runs into the left rail's first segment (no extra
   filler segment appears there).
2. **Panels slide into their rails**: top panel up, left panel left, bottom
   panel down, each clipped at the rail's inner edge (they pass *behind* the
   rail). Every applet slides by its own `hiddenOffset`; the panel's black
   backing and hairline go with it.
3. **AUTOHIDE morphs** from the full-width button into the 14 px blue rail
   segment (label fades). The left rail's segments stay where they were.
4. `hidden`: the rails slide off the screen edge and the window is hidden.

Reveal is the reverse. The frame is one transparent full-screen layer window
per screen (`exclusionMode: Ignore`, input region = what is drawn, or the whole
window while an applet is peeked); the space it reserves is held by 1 px
transparent **zone-reserver** windows. **The application area morphs too:** the
reserved zones follow their part's level (left zone with `leftLevel`, top and
bottom with `edgeLevel`; 20 → 72 px etc.), sampled at ~30 Hz — clients answer
each resize a frame or two late, so fewer, bigger steps look smoother — so
maximized windows resize smoothly with the frame, width first, then height. This re-lays-out clients every frame
(S12 warned about it); set `autohide.animateWindows: false` in `config.json` to
get the old behaviour instead — zones change once, after the animation when
hiding and before it when revealing. `modules/FrameWindow.qml`, `RailEdge.qml`
and `LeftRail.qml` are gone.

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

A terminal that slides down from under the top panel, LCARS-framed, with the
**bottom frame** (elbow + tab row + single rail) as its lower edge. Mockup:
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
- **Shell:** `$SHELL` (login shell from the environment), run inside tmux.
- **Height:** 50% of the primary screen's height by default (configurable,
  `terminal.heightRatio` in `config.json`).
- **Tabs: in v1.** New / close / select / rename; keyboard: `Ctrl+Shift+T`
  new, `Ctrl+Shift+W` close, `Ctrl+PgUp/PgDn` switch (inside the terminal
  window, handled by QML `Shortcut`s while it has focus). Tab label =
  index + session `title` (tmux `set-titles`, e.g. `htop · my_quickshell`;
  ✅ S16 — `foregroundProcessName` only shows `tmux: client` under tmux).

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
- **Toggle:** TERMINAL button in the top panel, plus a global shortcut via the
  same `.desktop` + `X-KDE-Shortcuts` mechanism →
  `qs ipc -c lcars call terminal toggle` (`IpcHandler { target: "terminal" }`).
- **Tabs:** several terminal items in a `StackLayout`, each attached to its
  own tmux session (see *Session persistence*); the tab row in the bottom
  frame selects them (`+ NEW`, `SPLIT`/`PIN` later).
- **Sessions survive hiding** (hiding only unmaps the window) **and reloads /
  shell restarts** (tmux keeps them).

### Session persistence: tmux (decision, 2026-11-26)

Quickshell's live reload rebuilds the QML tree, which would kill every
terminal pty on each save (and on any shell crash/restart).

**Decision:** keep **one** Quickshell config; each terminal tab runs
`tmux new-session -A -s lcars-<n>` (attach-or-create) instead of `$SHELL`
directly. The shell processes live in the tmux server, so a reload/crash
only drops the *viewer*; the tab reattaches on reload. tmux 3.8 is installed.

- tmux runs `$SHELL` inside it (its `default-shell`).
- **One tmux session per tab**, named `lcars-1`, `lcars-2`, … Our LCARS tab
  row is the UI; on startup the shell rebuilds tabs from
  `tmux list-sessions -F '#S'` filtered to `lcars-*`. Closing a tab =
  `tmux kill-session -t lcars-<n>`.
- Dedicated tmux config so tmux stays invisible and doesn't fight our UI:
  `tmux -L lcars -f <repo>/shell/terminal/tmux.conf` — separate server
  socket (`-L lcars`, doesn't touch your own tmux), `status off`,
  `mouse on`, `escape-time 0`, `default-terminal "tmux-256color"`,
  `set-titles on` (so `foregroundProcessName`/title still label the tab),
  and the prefix key left alone.
- Bonus: sessions can be attached from any other terminal
  (`tmux -L lcars attach -t lcars-1`) and survive restarting the shell.
- Rejected: separate `lcars-term` Quickshell config — second process
  (~50–100 MB), shared-code/import problems, frame↔terminal IPC both ways,
  extra unit and script work, and editing the terminal code still kills
  its sessions.
- ✅ Verified in S16: survives reload and full shell exit; colors, resize,
  mouse scrollback OK. Tab label must come from the session `title`
  (`foregroundProcessName` only ever shows `tmux: client`).

## Component library (`shell/lcars/`)

| Component       | Purpose                                                        |
|-----------------|----------------------------------------------------------------|
| `Theme.qml`     | Singleton: colors, font family, rail thickness, gaps, radii     |
| `Elbow.qml`     | L-shaped corner (`Shape`/`PathArc`); corner, arm widths, radius |
| `Pill.qml`      | Block with optional rounded left/right caps + label           |
| `Button.qml`    | Interactive `Box`/`Pill`: normal/hover/pressed/active/primary/disabled |
| `Rail.qml`      | Rail: run of segments with gaps; stretchable fillers (was `Bar.qml`) |
| `Applet.qml`    | Panel applet: content + margin, `segmentColor`; the rail draws a segment over it |
| `FrameEdge.qml` | Elbow + rail + panel (content slot) + hairline; `edge: top/bottom`, optional elbow (pill caps on secondary screens) |
| `Box.qml`       | Outlined / filled box with right-aligned label (outline/panel/highlight/primary) |
| `Hairline.qml`  | Thin frame line with rounded inner corner + scroll mark       |
| `Keypad.qml`    | Grid of small outlined buttons (desktops, quick actions)      |
| `Readout.qml`   | Slate panel: label, coral value, optional `Gauge`, dim detail line, free `content` area (phase 4) |
| `Gauge.qml`     | Segmented horizontal meter: `level` 0..1 over `cells` equal cells (phase 4) |

## Phases

### Phase 1 — Foundations

**Status (2026-11-26): ✅ done** — verified in a real LCARS login: splash
ends quickly (our `setStage("desktop")`), bar + GALLERY/KONSOLE work,
LOG OUT works (takes a few seconds while ksmserver closes apps → the button
now shows "LOGGING OUT…").
- `shell/lcars/`: `Theme` (singleton: palette, metrics, fonts, motion,
  `px()`/`font()`), `Label`, `Elbow`, `Pill`, `Box`, `Button`, `Rail`,
  `FrameEdge`, `Hairline`, `Keypad`.
- `shell/dev/Gallery.qml` — every component + live `uiScale` buttons
  (`qs ipc -c lcars call gallery toggle|open|close`).
- `shell/modules/PlaceholderBar.qml` — temporary top `FrameEdge` (GALLERY,
  KONSOLE, two-step LOG OUT) until the Phase 2 frame.
- `shell/services/Splash.qml` — `KSplash.setStage("desktop")` once the bar
  is up (`busctl --auto-start=no`, only if ksplash is running).
- IPC: `gallery`, `theme.setScale(real)/scale()`, `shell.reload()`.
- `session/` templates, `scripts/common.sh`, `install-`/`remove-`/
  `status-lcars_shell.sh` (installed + verified idempotent), `dev-nested.sh`
  (+ `scripts/nested-session.sh`), verified nested.

Learned while building:
- `import qs.lcars` / `qs.dev` / … works for subdirectories of the config;
  a file starting with `pragma Singleton` + `Singleton {}` is a singleton.
- IPC function names `show`/`hide` clash with `qs ipc show` → use
  `open`/`close`.
- Live reload very occasionally misses an edit (also seen in S6); fallback
  `qs ipc -c lcars call shell reload`.
- Scripts: `cmd | grep -q` under `pipefail` fails when grep exits early
  (SIGPIPE); `… | put_file` runs `put_file` in a subshell so its variables
  are lost → use `put_file < <(…)`.
- Repo layout, `shell.qml` entry, `Theme` singleton.
- Components: `Elbow`, `Pill`, `Box`, `Button`, `Rail`, `FrameEdge`,
  `Hairline`, `Keypad`.
- Dev gallery window showing every component.
- Session files + `install-`/`remove-`/`status-lcars_shell.sh`; LCARS
  session installed.
- Report `KSplash` stage `desktop` once the shell is up (avoid 30 s splash).

### Phase 2 — Frame

**Status (2026-11-26): ✅ done** — verified nested (1 and 2 outputs) and in
a real LCARS login (frame, wallpaper, autohide all functional; splash < 1 s).
- `services/Config.qml` (singleton): config + state files (schema above);
  `Theme.uiScale` bound to `config.uiScale` in `shell.qml`.
- `modules/Frame.qml` per screen (`Variants`): primary = top edge + left
  column + bottom edge with elbows; others = top/bottom with pill caps.
  Top/bottom are created before the left column so KWin fits the column
  between their exclusive zones (confirmed visually).
- (Phase 2 as first built; superseded by the single frame window, see *LCARS
  retract animation*): `FrameWindow`, `RailEdge`, `LeftRail`.
- `modules/LeftColumn.qml` (readout placeholders, ALERT, live AUTOHIDE),
  `modules/SessionButton.qml` (SESSION opens a slide-down panel: log out,
  switch user, sleep when `CanSuspend` is yes, reboot, shut down; each two-step).
- `modules/Wallpaper.qml` per screen on `WlrLayer.Background`,
  `ExclusionMode.Ignore`: image chosen by aspect fit, rotation by clock
  (`floor(minutes / interval) + screenIndex`, so screens differ and no state
  is needed), 1.5 s cross-fade, decode at screen size (`sourceSize`), CC BY
  credit readout that follows the frame mode.
- `shaders/starfield.frag` (+ committed `.qsb`, built by
  `scripts/build-shaders.sh`): static procedural fallback.
- `wallpapers/prescale.sh` (cover 3840×2160 → `~/.cache/lcars/wallpapers`,
  ~8 s for all 10, run by the installer) and `wallpapers/fetch.sh`.
- IPC: `frame toggleLeft|toggleTop|toggleBottom`.

Notes:
- `qs ipc` only sees instances on its own Wayland display: for the nested
  session use `WAYLAND_DISPLAY=wayland-lcars-dev qs ipc …`.
- Hidden mode has no on-screen way back until hold-to-peek (Phase 7):
  use the IPC (`frame setMode full`) for now.
- Not yet: rounded hairline corners where the column meets the top/bottom
  hairlines (they cross window boundaries); LCARS retract animation (Phase 7).
- Config loading (`config.json`), `Theme` metrics × `uiScale`, per-screen overrides.
- Primary screen: full frame (top, left and bottom rails with panels, elbows);
  other screens: top + bottom rails and panels with pill caps. Exclusive zones reserve space.
- Wallpaper `PanelWindow` (background layer): manifest, fetch script,
  credit readout, rotation; starfield shader fallback.
- Auto-hide core: `full`/`rails`/`hidden` modes, AUTOHIDE toggle, IPC
  `frame setMode`, zone-after-animation ordering (simple slide first).

### Phase 3 — Clock / stardate

**Status (2026-11-26): ✅ done** (live in the LCARS session + nested 2-output).
- **Decision (placement, revised):** stardate **and** clock both in the
  **top-left elbow** (`STARDATE 2026.11.26` over `HH:mm` + small seconds) —
  not strictly LCARS-faithful, but good use of the elbow space. The
  **bottom-left elbow stays ACCESS** = launcher entry point (Phase 6).
  Secondary screens (no elbows) show clock + stardate at the start of their
  top panel.
- **Layout changes (same session):** SESSION button moved to the right end
  of the top panel (next to GALLERY); left column order is now AUTOHIDE →
  CPU/MEM/PWR/NET → ALERT → filler.
- Qt Layouts lesson: a layout stretches if *any* child has
  `Layout.fillHeight` — the monitors' side strip made their group stretch
  and pushed it down; give such strips an explicit height instead.
- `services/Time.qml` singleton: one `SystemClock` (seconds) for all screens.
- `Elbow` gained `caption`, `labelSize` and a default content slot;
  `FrameEdge` passes `elbowCaption`, `elbowLabelSize`, `elbowExtra`.

- Time, date, and a stardate.
- **Decision:** stardate = the real date formatted `YYYY.MM.DD`
  (e.g. `2026.11.25`), shown under a `STARDATE` label in coral. Implemented
  with `Qt.formatDateTime(clock.date, "yyyy.MM.dd")` driven by Quickshell's
  `SystemClock` (precision: minutes is enough for the stardate; seconds for
  the clock).

### Notifications (minimal) — pulled forward, 2026-11-26

**Why:** VS Code froze twice in the LCARS session. Core dump: its main
thread was in libnotify `notify_get_server_caps` → synchronous
`g_dbus_proxy_new_for_bus_sync(org.freedesktop.Notifications)`. With no
server, D-Bus activates `plasma_waitforname`, which waits ~60 s for
plasmashell and then fails ("Service was not registered within timeout") —
the caller is blocked the whole time. **Any session without plasmashell
must own `org.freedesktop.Notifications` from the start.**

- `services/Notifications.qml` (singleton): `NotificationServer`
  (`keepOnReload`, plain-text body, actions); expiry handled centrally by
  one 500 ms timer over per-id deadlines (default 6 s, `expireTimeout` if
  given, critical/resident never), pause while hovered.
- `modules/NotificationPopups.qml`: up to 4 cards, newest first, top-right
  of the primary screen's work area (exclusiveZone 0 → KWin keeps it below
  the frame); elbow header with app name (red for critical), coral summary,
  body, action buttons, received time; click to dismiss.
- Verified live: server answers `GetCapabilities` in ~8 ms (body,
  actions); normal/action/critical cards render; expiry independent per
  card.
- Lesson: a `Repeater` over a recomputed JS array recreates every delegate
  on each change — keep timers/timestamps in the service, keyed by id.
- Still Phase 6: history panel, DND, grouping, images/markup, OSD.

### Phase 4 — System readouts

**Status (2026-11-26):** built, checked live on the desktop (CPU/MEM/NET
respond to load; PWR shows the no-battery state). Panels follow
`mockups/ver03/desktop-frame.svg`: label top-left (slate), value top-right
(coral), a 10-cell segmented meter, and a dim detail line bottom-right.
**Decision:** panels show both the meter and the number.

**As built:**
- `lcars/Gauge.qml` — `level` (0..1) lit across `cells` (default 10) equal
  cells that fill the width (cell gap `meterCellGap`); lit = blue, empty =
  `slate700`, red when the panel's `alert` is set.
- `lcars/Readout.qml` — `label`, `value`, `level` (< 0 hides the meter),
  `alert`, `detail`; the default `content` slot is the area under the title row
  (NET puts its DN/UP lines there). Height `readoutHeight`.
- `services/SystemStats.qml` (singleton) — one 2 s timer, polling only while
  `users > 0` (`LeftColumn` does `users++` on creation and `users--` on
  destruction, so nothing is read in Rails/Hidden mode). Reads files with a
  blocking `FileView` (`reload()` + `text()`), no processes spawned.

| Panel | Source | Value / meter | Detail line |
|---|---|---|---|
| CPU | `/proc/stat` first line; busy = Σ(user…steal) − idle − iowait, as a delta between samples | busy share, % | `LOAD x.xx` (1-min, `/proc/loadavg`) |
| MEM | `/proc/meminfo`: `MemTotal`, `MemAvailable` | (total − available)/total, % | `used / total GB` (binary GB, 1 decimal) |
| PWR | `Quickshell.Services.UPower` `displayDevice` | battery % + meter; no battery → `AC` with a full meter | `AC · CHARGING` / `AC · FULL` / `BATT · 2H 10M` / `MAINS · NO BATTERY` |
| NET | `/proc/net/route` (default-route interface with the lowest metric), `/proc/net/dev` byte deltas | link type: `WLAN` (`wl*`), `ETH` (`en*`/`eth*`), `VPN` (`tun*`/`wg*`/`tailscale*`), else the name; `OFFLINE` without a default route | interface name; `DN`/`UP` lines in blue (`B/S`, `KB/S`, `MB/S`) |

- Meter turns red at ≥ 90 % (CPU, MEM) and when discharging at ≤ 20 % (PWR).
- Rates/CPU need two samples, so the first tick after start (or after the
  interface changes) shows `—`/0 %.
- NET uses `/proc` rather than `Quickshell.Networking` (S14 workaround).
- The mockup's decorative codes (`11-0400`, `04-11`) were replaced by real
  data in the detail line.
- Unverified: `UPowerDevice.percentage` is treated as a 0..1 fraction (as most
  Quickshell configs do); this desktop has no battery to confirm. If a laptop
  shows `1%` at full charge, divide by 100 in `SystemStats.power`.
- Layout gotcha: Antonio's natural line height makes two 13 px NET lines
  overflow the 62 px panel — the lines get an explicit 14 px height.

**Selectable monitors (2026-11-26):** the left column shows a user-chosen
subset of a registry of monitors, picked in a live "applet" window.

- `services/Monitors.qml` (singleton) — registry (`all`, display order = registry
  order: `cpu`, `mem`, `pwr`, `net`, `gpu`, `cputemp`, `disk`), `available(id)`,
  `offered` (available ones), `selected` (valid + available ids in registry
  order, capped at `max` = 5), `toggle(id)` (returns false when the cap blocks
  adding), and `view(id)` → `{ label, value, level, alert, detail, lines }`
  for a `Readout`. `view` only reads `SystemStats`, so bindings stay live.
- Selection is **state**, not config: `monitors` in
  `$XDG_STATE_HOME/lcars/state.json` (a list of ids), via
  `Config.monitorIds` / `Config.setMonitorIds()`. Missing key → default
  `["cpu","mem","pwr","net"]`. Unknown/unavailable ids are ignored.
- `modules/MonitorReadout.qml` — a `Readout` bound to `Monitors.view(monitorId)`;
  used by both the left column (a `Repeater` over `Monitors.selected`) and the
  picker.
- `modules/MonitorPicker.qml` — `FloatingWindow` (like the gallery) with one
  live card per *available* monitor: click toggles it; blue outline + `SHOWN`
  when in the left panel, dimmed + `HIDDEN` when off; at the cap a red
  "LIMIT REACHED" notice shows for 2.5 s. It bumps `SystemStats.users`, so it
  keeps polling while open. No reordering: the column uses registry order.
- Opening: launcher → **LCARS** group → *LCARS Monitors* (also found by
  searching "monitors", "gpu", …), or `qs ipc -c lcars call monitors
  open|close|toggle`. Scripting: `monitors selected` prints the ids,
  `monitors set cpu,gpu,disk` replaces the selection.
- Launcher **LCARS group** (`Apps.lcarsEntries`): the shell's own tools as
  entries with the same fields as a `DesktopEntry` plus `lcars: true` and a
  `run()` callback (`Apps.launch` calls it instead of `kioclient`). Entries:
  *LCARS Monitors* and *LCARS Gallery* (the GALLERY button left the left
  column; `qs ipc -c lcars call gallery toggle` still works). They also show
  under ALL and in search. Floating-window state lives in `Overlays`
  (`galleryOpen`, `monitorsOpen`); `shell.qml` loads the windows with
  `LazyLoader`.
- Layout: the monitor strip is hidden when nothing is selected, and the left rail's
  AUTOHIDE button follows the monitors applet (it sits at a placeholder
  applet's position).

**New monitors and where their data comes from** (`SystemStats`):

| Monitor | Source | Value / meter | Detail |
|---|---|---|---|
| GPU | AMD amdgpu sysfs: `/sys/class/drm/card?/device/{gpu_busy_percent,mem_info_vram_used,mem_info_vram_total}`; temperature = hwmon `temp*` labelled `junction` under that device | busy % | `31°C · 0.7/8.0 GB`; red at ≥ 90 % busy or ≥ 90 °C |
| CPU TEMP | hwmon of `k10temp`/`coretemp`/`zenpower`, the `temp*` labelled `Tctl`/`Tdie`/`Package id 0` | °C, meter = °C/100 | sensor label; red at ≥ 85 °C |
| DISK | `df -P -B1 /` every 30 s (no /proc file; needs statvfs) | used share of `/` | `172 / 929 GB` (binary GB); red at ≥ 90 % |

- hwmon and card numbers change between boots, so a one-shot `sh` discovery
  script runs at startup and reports the paths; a monitor whose files aren't
  found is `available() == false` and simply isn't offered (NVIDIA/Intel GPUs
  are not supported — NVIDIA would need `nvidia-smi`).
- Sampling covers every monitor whenever `users > 0`, selected or not (the
  picker needs them all); the cost is a handful of small sysfs reads per 2 s.

- Not done: Rails-mode readouts in the left strip (see *Auto-hide*), per-core
  or temperature/disk readouts.

### Phase 5 — Media / audio
- Volume + mute via `Quickshell.Services.Pipewire`. No volume OSD (the
  volume readout is enough). Left `−` / middle `MUTE` (red when muted) /
  right `+` boxes under the readout, 5% steps.
- Now-playing + transport controls via `Quickshell.Services.Mpris`, in the
  top panel (`modules/MediaControls.qml`).
- GALLERY moved to the left column under AUTOHIDE (interim placement), then into the
  launcher's LCARS group (Phase 4, selectable monitors).

### Phase 6 — Notifications, app launcher, drop-down terminal

**Status (2026-11-26):** 6a launcher + switcher + task row ✅ done
(`5a48765`), checked live and accepted. Split: 6a launcher + switcher,
6b drop-down terminal (⬜), 6c full notifications (⬜; minimal server ✅
pulled forward). Launcher/switcher decisions: launcher fills the
application area inside the frame (not a centered overlay), with the
category column; switcher = **both** a task row in the bottom panel and an
LCARS switcher overlay with its own shortcut (KWin Alt+Tab stays); launcher
shortcut `Meta+Space` (unbound in kglobalshortcutsrc). Apps launch via
`kioclient exec <desktop file>` → own `app-<id>@<uuid>.service` (verified),
so they survive shell restarts.

**6a as built:**
- `services/Apps.qml` — catalogue (`DesktopEntries.applications`, `noDisplay`
  filtered, de-duplicated), 11 LCARS groups from freedesktop main categories
  (empty groups hidden), per-term fuzzy score (name prefix 100 · word prefix
  80 · substring 60 · generic name/keywords 40 · id 30 · comment 15 ·
  subsequence 8; every term must match), launch via
  `sh -c '… kioclient exec <resolved .desktop path>'` (the `applications:`
  URL form hangs, and so does `kstart --application`).
- `modules/Launcher.qml` — fills the work area (`exclusiveZone 0`),
  `keyboardFocus: Exclusive` while open; keys: type · ↑↓ PgUp/PgDn · Tab /
  Shift+Tab category · Enter launch · Esc close. Toggles: Meta+Space, IPC
  `launcher toggle|open|close`, clicking the ACCESS elbow (turns white while
  open).
- `modules/Switcher.qml` — Meta+X / IPC `switcher …`: windows on the current
  desktop, most recently used first (`SortLastActivated`), as cards; type to
  filter, arrows/Tab move, Enter activate, Shift+Del or middle click close.
  Starts on the *previous* window like Alt+Tab. No left column: a thin
  elbow + strip (`OverlayHeader.columnWidth: Theme.stripWidth`), key legend
  in the filter caption, desktop name in the subtitle. Opening it takes keyboard
  focus, which deactivates the window below — so the active one is recorded
  at open time.
- `modules/TaskRow.qml` — bottom-edge buttons per screen (`filterByScreen`,
  current desktop), click activates / minimizes the active one, middle click
  closes. Replaces the KONSOLE test button.
- `modules/OverlayHeader.qml` — shared elbow + rail + title + counter header.
- `services/Overlays.qml` — launcher/switcher open state (mutually exclusive).
- Lessons: `TasksModel` roles are capitalised (`AppName`, `IsActive`) and
  QML forbids upper-case property names, so delegates use
  `required property var model` + `model.AppName`. `AppId` is the desktop
  id → `DesktopEntries.byId()` for icons. `DesktopEntries` fills
  asynchronously; bindings over `.values` update when it does.
- `NotificationServer` with LCARS popups and a history panel.
- App launcher overlay over `DesktopEntries` with fuzzy search, toggled via
  the launcher shortcut (see *Launcher shortcut*). Quickshell's
  `GlobalShortcut` is Hyprland-only, hence the `qs ipc` route on KWin.
- Drop-down terminal via `qmltermwidget` + tmux (dependencies:
  `qmltermwidget`, `tmux`), LCARS color scheme, slide animation, tabs as
  tmux sessions on a private `-L lcars` server, `F12` toggle, 50% height,
  `$SHELL`.

### Phase 7 — Desktop completeness
**Status (2026-12-03): ▶ in progress** — the task row/switcher, session menu,
and system tray host are built; desktop keypad, red-alert mode, and remaining
auto-hide polish are open.

- `modules/SystemTrayApplet.qml` hosts StatusNotifier items: primary activation,
  secondary activation, and each item's DBus menu. JamesDSP registration and
  activation are verified live.
- `modules/CalendarPanel.qml` implements the month calendar popup triggered by
  the primary top-left elbow, including year navigation and weekend coloring;
  live interaction is verified and broader layout checks remain.
- Still to do: desktops keypad via `VirtualDesktopInfo` (real desktops + create),
  red-alert mode, hold-to-peek shortcut, and fullscreen auto-hide.
- Manual check remaining: visually verify the LCARS tray panel and a client
  context menu; verify calendar layout at default/compact scales and on
  secondary screens.

## Repo layout (proposed)

```
my_quickshell/
├── PLAN.md
├── .gitignore
├── install-lcars_shell.sh
├── remove-lcars_shell.sh
├── status-lcars_shell.sh
├── dev-nested.sh       # nested KWin + own D-Bus for dev (size/outputs/scale flags)
├── scripts/
│   ├── common.sh       # shared narrated-output helpers for the three scripts
│   └── nested-session.sh  # runs inside the nested KWin
├── mockups/            # SVG design references, one folder per iteration
│   ├── ver01/
│   ├── ver02/
│   └── ver03/          # current
├── spikes/             # Phase 0 experiments, one folder each + README result
├── wallpapers/
│   ├── *.jpg           # downscaled copies, ≤ 6 MB each (originals: see manifest)
│   ├── wallpapers.json # manifest: id, title, shortTitle, credit, source, size, shape
│   ├── fetch.sh        # re-download full-resolution originals from the manifest
│   └── prescale.sh     # screen-sized copies into ~/.cache/lcars/wallpapers
├── shell/
│   ├── shell.qml
│   ├── lcars/          # reusable components + Theme
│   ├── dev/            # component gallery and other dev-only windows
│   ├── modules/        # frame, clock, stats, media (Phase 1: PlaceholderBar)
│   ├── services/       # data providers (Phase 1: Splash)
│   └── .qmlls.ini      # empty; enables QML tooling (gitignored)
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

**Status (2026-11-26):** ✅ **all Phase 0 spikes executed** — S5–S15
(2026-11-25; 10 passed, S14 with a workaround) and the session spike S1–S4
(2026-11-26, passed; splash-delay finding). Added afterwards: **S16** (tmux inside
`QMLTermWidget`, 2026-11-26) ✅ passed. Test shortcuts, the config symlink
and temp files were cleaned up afterwards; spike code + READMEs remain in
`spikes/`. `qmltermwidget` was installed for S9.

### Already answered (read-only checks, 2026-11-25)

| Question | Result |
|---|---|
| Does `qs list` exist (for the status script)? | ✅ yes — `log`, `list`, `kill`, `ipc` subcommands |
| Are `JsonAdapter`, `FileView`, `IpcHandler`, `WlrKeyboardFocus`, `NotificationServer`, `SystemTray`, `DesktopEntries`, `SystemClock` in 0.2.1? | ✅ present; behaviour confirmed for `FileView`/`JsonAdapter` (S7), `IpcHandler`/`WlrKeyboardFocus` (S10–S12), `NotificationServer` (S13) |
| Is there a Quickshell networking module? | ✅ `Quickshell.Networking` exists — but no wired devices in 0.2.1 (S14) |
| Is `qmltermwidget` installed? | ✅ installed during S9 (`qmltermwidget-0.2.0^20260531git8913504-2.fc45`) |
| Plasma targets | `plasmashell` is `WantedBy=plasma-core.target`; `plasma-workspace.target` pulls kglobalaccel, polkit agent, powerdevil, … |

### Results (2026-11-25, no-logout spikes)

| # | Result | Key finding | README |
|---|---|---|---|
| S5 | ✅ | `.desktop` + `X-KDE-Shortcuts` auto-registers; launches as `app-…@uuid.service`; `Exec` cached until remove/re-add | [05-kde-shortcuts](spikes/05-kde-shortcuts/README.md) |
| S6 | ✅ | reload through symlink ~0.5 s; use `console.info` | [06-reload-symlink](spikes/06-reload-symlink/README.md) |
| S7 | ✅ | `JsonAdapter` live config + `writeAdapter()` state; bad JSON safe | [07-json-config](spikes/07-json-config/README.md) |
| S8 | ✅ | `org.kde.taskmanager` works; desktop switch via KWin D-Bus `current` | [08-taskmanager](spikes/08-taskmanager/README.md) |
| S9 | ✅ | `QMLTermWidget` works incl. typing; `foregroundProcessName` for tabs | [09-qmltermwidget](spikes/09-qmltermwidget/README.md) |
| S10 | ✅ | key release detected; 0.3–0.6 s trigger latency → fallbacks | [10-keyboard-peek](spikes/10-keyboard-peek/README.md) |
| S11 | ✅ | smooth after `mapped`-flag fix; input mask passes clicks | [11-slide-mask](spikes/11-slide-mask/README.md) |
| S12 | ✅ | maximized windows resize ~10 ms after zone change, one step | [12-exclusive-zone](spikes/12-exclusive-zone/README.md) |
| S13 | ✅ | nested KWin + `dbus-run-session` = own notification server; also `--output-count`/`--scale` | [13-nested-kwin](spikes/13-nested-kwin/README.md) |
| S14 | ⚠️ | `Quickshell.Networking` doesn't list wired devices → `/proc/net/dev` + `nmcli` | [14-networking](spikes/14-networking/README.md) |
| S15 | ✅ | fullscreen windows cover layer `Top` | [15-fullscreen-stacking](spikes/15-fullscreen-stacking/README.md) |
| S16 | ✅ | tmux in `QMLTermWidget`: session + running command survive reload and full qs exit; 256/truecolor, resize, wheel scrollback OK; tab label from `title` (not `foregroundProcessName`) | [16-tmux-terminal](spikes/16-tmux-terminal/README.md) |
| S1–S4 | ✅ | `/usr/local` session dir listed; `DESKTOP_SESSION` switches per login; drop-in suppresses plasmashell only there; bar starts with `plasma-core`. ⚠️ 30 s splash without plasmashell → `KSplash.setStage("desktop")` | [01-04-session](spikes/01-04-session/README.md) |

Details: `spikes/NN-*/README.md`.

### Spikes

Order: current-session spikes first, then nested KWin, then the
log-out/log-in session spike last (it's the only disruptive one).

| # | Status | Question | Method | Pass | Fallback |
|---|---|---|---|---|---|
| S5 | ✅ done | Does `X-KDE-Shortcuts` in a user `.desktop` register a global shortcut? | `spike-shortcut.desktop` (`Exec=notify-send S5`, `X-KDE-Shortcuts=Meta+Ctrl+F11`) → `kbuildsycoca6` → press it; inspect `kglobalshortcutsrc [services]` | notification appears without touching System Settings | add the binding via System Settings / `kwriteconfig6` in the installer |
| S6 | ✅ done | Does live reload work through the config symlink? | `~/.config/quickshell/lcars-spike` → `spikes/06…/shell`; `qs -c lcars-spike`; edit a file | log shows reload, UI updates | use `qs -p <real path>` in dev |
| S7 | ✅ done | `FileView` + `JsonAdapter`: live read of config, write of state? | bind a label to a JSON key; edit the file externally; call `writeAdapter()` to a state file | label updates on save; state file written | `Process` + `jq`, or manual `JSON.parse` |
| S8 | ✅ done | Does `org.kde.taskmanager` work inside Quickshell? | `TasksModel` list (title, `IsActive`, `IsFullScreen`, screen); `VirtualDesktopInfo` count/current + switch | live list matches open windows; switching works | KWin scripting + D-Bus bridge |
| S9 | ✅ done | Does `QMLTermWidget` load in Quickshell? | install pkg; terminal in a `FloatingWindow`; type, run `htop`; read qmltypes for item/session/props | usable terminal, API names recorded | run Konsole/foot positioned by a KWin script |
| S10 | ✅ done | Layer-shell keyboard focus on KWin + key-release detection | `PanelWindow` with `OnDemand` then `Exclusive`; show via `qs ipc` from a shortcut; log key press/release while the key is held | keys received; release of the held key detected | tap-to-peek with timeout |
| S11 | ✅ done | Slide animation + input `mask` | full-height panel, content slides; `Region` mask follows; click through the uncovered area | smooth (no visible stutter); clicks pass through | animate surface height instead |
| S12 | ✅ done | Exclusive zone → maximized windows resize once | bar with `exclusiveZone` toggled 60↔0 via ipc; maximized Konsole | window resizes on each toggle, no flicker loop | — (core assumption; rethink auto-hide) |
| S15 | ✅ done | Does KWin stack fullscreen windows above layer `Top`? | S12 bar + fullscreen video | note result → fullscreen auto-hide needed for visuals or just for CPU | — |
| S14 | ⚠️ done (workaround) | `Quickshell.Networking` API | read its types; show active connection + rates | enough for the NET readout | `/proc/net/dev` + `nmcli` |
| S13 | ✅ done | Nested KWin dev loop | `dbus-run-session -- kwin_wayland --width 1280 --height 720 --exit-with-session session.sh` (KWin 6 has no `--windowed`); try `NotificationServer` there + `notify-send` into that bus | shell runs nested; owns `org.freedesktop.Notifications` on the nested bus | stop plasmashell temporarily while testing |
| S16 | ✅ done | Does tmux run cleanly inside `QMLTermWidget` and survive a reload? | `QMLTermSession` with `setShellProgram("tmux")` + `setArgs(["-L","lcars-spike","-f",conf,"new-session","-A","-s","s16"])`; check 256 colors, mouse, resize, title/`foregroundProcessName`; edit the QML (reload) → same session, scrollback intact | colors/mouse/resize OK; session and its running command survive reload | separate `lcars-term` config |
| S1–S4 | ✅ done | **Session spike** (log out/in): session dir, `DESKTOP_SESSION`, plasmashell drop-in, unit ordering | `sudo -A` install `lcars-spike.desktop` in `/usr/local/share/wayland-sessions`; drop-in + `lcars-spike.service` running a hello-bar config; log in; check `systemctl --user show-environment`, plasmashell absent, bar present, `systemd-analyze --user critical-chain`; log back into Plasma and confirm it's untouched | session listed; var = lcars path then reverts; plasmashell suppressed only there; bar starts with `WAYLAND_DISPLAY` | `/usr/share` dir; wrapper `Exec` with `LCARS_SESSION=1`; different `After=` |

Escape hatch during S1–S4: `Ctrl+Alt+T` (Konsole via kglobalaccel) still
works with no shell; or switch to a TTY and run
`systemctl --user disable lcars-spike` / remove the drop-in.

## Spec checklist (before implementation)

### A. Before Phase 1
- [x] **Phase 0 — verification spikes** defined and the 11 no-logout spikes
      executed (S5–S15, see *Phase 0 → Results*).
- [x] **Phase 0 — session spike S1–S4** — passed (`spikes/01-04-session/`).
- [x] **Dev loop for exclusive D-Bus names** — decided: nested KWin
      (`dbus-run-session -- kwin_wayland --width … --height …
      --exit-with-session <script>`; no `--windowed` in KWin 6) via a
      `dev-nested.sh` helper (S13).
- [x] **Version control** — repo committed (wallpapers ≤ 6 MB each,
      committed directly); `.gitignore` covers editor files, `.qmlls.ini`,
      QML caches, runtime `state.json`/logs, `wallpapers/originals/` and
      `wallpapers/cache/`. Spike `results-*.txt` and screenshots are kept.
- [x] **Theme metrics table** — see *Visual language → Theme metrics*.
- [ ] **Config schema + state split** — full `config.json` with defaults;
      shell-written state in `~/.local/state/lcars/state.json`.
- [x] **Terminal as separate instance** — decided **no**: one config, tabs
      run inside tmux (`-L lcars`) so sessions survive reloads.
- [x] **Spike S16** — qmltermwidget + tmux passed (`spikes/16-tmux-terminal/`).

### B. Before the phase that needs it
- [ ] Interaction spec per frame element (clicks, wheel, right-click).
- [ ] Desktops keypad: show the real desktops (+ create) vs fixed N
      (this machine has 1 desktop).
- [ ] Popup/menu style + mockup (tray menus, session menu, volume).
- [ ] Calendar layout validation at default/compact scales and on secondary
      screens (year navigation and weekend coloring verified; implementation:
      `shell/modules/CalendarPanel.qml`; mockup: `mockups/ver03/calendar-panel.svg`).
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


# Other ToDo Items

- [ ] Make sure the window switcher and app launcher don't show up in the task list