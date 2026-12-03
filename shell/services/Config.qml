pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Settings for the whole shell, split into two JSON files with different owners:
//
//   config: $XDG_CONFIG_HOME/lcars/config.json  — edited by hand OR by the LCARS
//           Configuration window (ConfigWindow.qml, through the setters below).
//           Watched for changes, so edits apply live (no restart). Schema: PLAN.md →
//           "Configuration file". Every key is optional; the defaults are the property
//           values in the `cfg` adapter below, so a missing file or key is fine, and
//           invalid JSON simply keeps the last good values. A change made through a
//           setter rewrites the whole file (keys not in the schema are dropped).
//   state:  $XDG_STATE_HOME/lcars/state.json    — written by the SHELL, so it survives
//           restarts. Holds choices made in the UI: `leftHidden`, `topHidden` and
//           `bottomHidden` (one per panel) and `monitors` (the left-column monitor picker).
//           It is loaded synchronously at startup (no flash of the wrong mode) and
//           rewritten automatically whenever one of its properties is assigned.
//
// This is a singleton (`pragma Singleton` above plus the `Singleton` root type): QML
// creates exactly one instance, reachable from any file that imports qs.services by
// the file name, e.g. `Config.uiScale`. Consumers read the `readonly` properties
// (declarative bindings: an expression that reads them is re-evaluated whenever a
// value changes, so the UI follows edits of config.json automatically) and change
// state only through the setters: setMonitorIds(), toggleLeft(), toggleTop(), toggleBottom().
// screenValue() looks up a per-output override with a global fallback.
// The directories are created by install-lcars_shell.sh.
Singleton {
    // `id` names this object so the code inside can refer to it (`root.configDir`).
    id: root

    // `readonly property <type> name: <expression>` declares a typed property whose
    // value is a binding. XDG base-directory spec: use the env var if set and
    // non-empty, else the default under $HOME (`||` falls back on "" as well).
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/lcars"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/lcars"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/lcars"

    // ---- config (see PLAN.md → Configuration file) ------------------------
    // Thin read-only views of the `cfg` adapter further down, with sanitising where a
    // bad value would break the UI. shell.qml feeds uiScale into Theme.uiScale, which
    // multiplies every metric (non-positive values fall back to 1.0).
    readonly property real uiScale: cfg.uiScale > 0 ? cfg.uiScale : 1.0
    readonly property string primaryScreen: cfg.primaryScreen
    readonly property var screens: cfg.screens          // { "<output>": { wallpaper: "<id>" } }
    readonly property string wallpaperMode: cfg.wallpaper.mode          // rotate | fixed | starfield
    // At least 1 minute, so a 0 or negative value can't make the wallpaper spin.
    readonly property int wallpaperIntervalMin: Math.max(1, cfg.wallpaper.intervalMin)
    readonly property string wallpaperFixed: cfg.wallpaper.fixed
    // Maximized windows follow the frame animation (true) or resize once at the end/start (false).
    readonly property bool animateWindows: cfg.autohide.animateWindows
    readonly property real terminalHeightRatio: cfg.terminal.heightRatio
    readonly property int panelButtonRadius: cfg.panel.buttonRadius          // logical px, scaled by uiScale at use
    // How far a rail segment overhangs its applet on each side: logical px, 0…20, scaled at use.
    readonly property int appletMargin: Math.min(20, Math.max(0, cfg.panel.appletMargin))
    // Thickness of every rail, logical px, 6…30.
    readonly property int railThickness: Math.min(30, Math.max(6, cfg.panel.railThickness))
    // How an overlay takes over the panels: tuck | roll | cascade | colour (unknown values: tuck).
    readonly property string overlaySwap: ["tuck", "roll", "cascade", "colour"].includes(cfg.panel.overlaySwap) ? cfg.panel.overlaySwap : "tuck"
    // Which launcher overlay answers Meta+Space: classic | lcars (unknown values: classic).
    readonly property string launcherStyle: cfg.launcher.style === "lcars" ? "lcars" : "classic"
    readonly property string notificationStyle: cfg.notifications.style === "pill" ? "pill" : "classic"
    // Font sizes, logical px, clamped to 8…72 (Theme applies uiScale).
    readonly property int fontMicro: clampFont(cfg.fonts.micro)
    readonly property int fontLabel: clampFont(cfg.fonts.label)
    readonly property int fontBody: clampFont(cfg.fonts.body)
    readonly property int fontItem: clampFont(cfg.fonts.item)
    readonly property int fontValue: clampFont(cfg.fonts.value)
    readonly property int fontHeadline: clampFont(cfg.fonts.headline)
    readonly property int fontDisplay: clampFont(cfg.fonts.display)
    function clampFont(px: int): int { return Math.min(72, Math.max(8, px)) }
    // Hide animation: ms per panel (at least 1) and the zone update period.
    readonly property int retractMs: Math.max(1, cfg.autohide.retractMs)
    readonly property int zoneIntervalMs: Math.max(16, cfg.autohide.zoneIntervalMs)
    // Click a rail applet to slide it out while its panel is hidden.
    readonly property bool appletPeek: cfg.autohide.appletPeek
    // The top panel's hide handle is a blue block at the right end of the top rail,
    // `topHandleWidth` logical px wide (4…60). The bottom panel's hide handle mirrors it.
    readonly property int topHandleWidth: Math.min(60, Math.max(4, cfg.panel.topHandleWidth))
    // Hidden applets open on a click (default) or when the pointer rests on their segment.
    readonly property bool hoverReveal: cfg.autohide.reveal === "hover"
    // Per-screen setting with a global fallback: screenValue("DP-3", "wallpaper", "")
    // returns config.screens["DP-3"].wallpaper, or "" if that output/key isn't set.
    // (Functions take typed parameters and a return type; `var` means "any value".)
    function screenValue(name: string, key: string, fallback: var): var {
        const s = screens ? screens[name] : undefined
        return s && s[key] !== undefined ? s[key] : fallback
    }

    // ---- config setters (each one rewrites config.json, see configFile) -----
    function setUiScale(scale: real): void { cfg.uiScale = scale }
    function setPrimaryScreen(name: string): void { cfg.primaryScreen = name }
    function setPanelButtonRadius(radius: int): void { cfg.panel.buttonRadius = radius }
    function setAppletMargin(margin: int): void { cfg.panel.appletMargin = margin }
    function setRailThickness(thickness: int): void { cfg.panel.railThickness = thickness }
    function setOverlaySwap(style: string): void { cfg.panel.overlaySwap = style }
    function setLauncherStyle(style: string): void { cfg.launcher.style = style === "lcars" ? "lcars" : "classic" }
    function setNotificationStyle(style: string): void { cfg.notifications.style = style === "pill" ? "pill" : "classic" }
    function setFontMicro(px: int): void { cfg.fonts.micro = px }
    function setFontLabel(px: int): void { cfg.fonts.label = px }
    function setFontBody(px: int): void { cfg.fonts.body = px }
    function setFontItem(px: int): void { cfg.fonts.item = px }
    function setFontValue(px: int): void { cfg.fonts.value = px }
    function setFontHeadline(px: int): void { cfg.fonts.headline = px }
    function setFontDisplay(px: int): void { cfg.fonts.display = px }
    function setWallpaperMode(mode: string): void { cfg.wallpaper.mode = mode }
    function setWallpaperIntervalMin(minutes: int): void { cfg.wallpaper.intervalMin = minutes }
    function setWallpaperFixed(id: string): void { cfg.wallpaper.fixed = id }
    function setAnimateWindows(on: bool): void { cfg.autohide.animateWindows = on }
    function setRetractMs(ms: int): void { cfg.autohide.retractMs = ms }
    function setZoneIntervalMs(ms: int): void { cfg.autohide.zoneIntervalMs = ms }
    function setAppletPeek(on: bool): void { cfg.autohide.appletPeek = on }
    function setRevealMode(mode: string): void { cfg.autohide.reveal = mode === "hover" ? "hover" : "click" }
    function setTopHandleWidth(px: int): void { cfg.panel.topHandleWidth = px }

    // ---- state ------------------------------------------------------------
    // Each panel (left column, top edge, bottom edge) hides on its own; its rail always stays.
    // Read the flags; toggle them with the toggle functions. Assigning to `st` below is what
    // triggers the write of state.json (see stateFile).
    readonly property bool leftHidden: st.leftHidden
    readonly property bool topHidden: st.topHidden
    readonly property bool bottomHidden: st.bottomHidden
    function toggleLeft(): void { st.leftHidden = !st.leftHidden }
    function toggleTop(): void { st.topHidden = !st.topHidden }
    function toggleBottom(): void { st.bottomHidden = !st.bottomHidden }
    // Ids of the monitors chosen for the left column (the registry is services/Monitors.qml).
    // A missing key in the file means the default set. Display order is the registry's, not
    // the order stored here. Monitors.selected filters this list, so unknown or unavailable
    // ids are harmless.
    readonly property var monitorIds: Array.from(st.monitors)
    function setMonitorIds(ids: var): void { st.monitors = ids }

    // FileView reads (and can write) one file. A JsonAdapter child maps the JSON
    // document onto QML properties: each `property` below is a key, and its initial
    // value is the default used when the key (or the whole file) is missing.
    // Nested objects are declared as `JsonObject`s. Loading is asynchronous here, so
    // the defaults apply for the first moments after startup.
    FileView {
        id: configFile
        path: root.configDir + "/config.json"
        // Re-read when the file changes on disk (`onFileChanged` is the handler of
        // the `fileChanged` signal; QML derives `on<Signal>` names automatically).
        watchChanges: true
        onFileChanged: reload()
        // A missing config file is normal; stay quiet.
        printErrors: false
        // Set through the setters above (not on load): save the whole document.
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: cfg
            property real uiScale: 1.0
            property string primaryScreen: ""
            // Free-form map, hence a plain `var`; the parentheses make `{}` an object literal.
            property var screens: ({})
            property JsonObject wallpaper: JsonObject {
                property string mode: "rotate"
                property int intervalMin: 30
                property string fixed: ""
            }
            property JsonObject autohide: JsonObject {
                property bool animateWindows: true
                property int retractMs: 300
                property int zoneIntervalMs: 33
                property bool appletPeek: true
                property string reveal: "click"
            }
            property JsonObject terminal: JsonObject {
                property real heightRatio: 0.5
            }
            property JsonObject panel: JsonObject {
                property int buttonRadius: 5
                property int appletMargin: 8
                property int railThickness: 14
                property int topHandleWidth: 40
                property string overlaySwap: "tuck"
            }
            property JsonObject launcher: JsonObject {
                property string style: "classic"
            }
            property JsonObject notifications: JsonObject {
                property string style: "classic"
            }
            // Font sizes in logical px (before uiScale), one per Theme font token.
            property JsonObject fonts: JsonObject {
                property int micro: 11
                property int label: 12
                property int body: 16
                property int item: 18
                property int value: 22
                property int headline: 26
                property int display: 40
            }
        }
    }

    // The shell-owned file. Unlike config.json this one is written: whenever a
    // property of the adapter is assigned (toggleLeft / setMonitorIds), the adapter
    // emits `adapterUpdated`, and writeAdapter() saves the whole JSON document.
    // blockLoading makes the initial read synchronous, so the saved frame mode is
    // known before the first frame is drawn. No watchChanges: only we write it.
    FileView {
        id: stateFile
        path: root.stateDir + "/state.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: st
            property bool leftHidden: false
            property bool topHidden: false
            property bool bottomHidden: false
            // A typed list, not `var`: JsonAdapter did not load a saved array into a
            // `var` property, so the choice was lost whenever the shell restarted.
            property list<string> monitors: ["cpu", "mem", "pwr", "net"]
        }
    }
}
