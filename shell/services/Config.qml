pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// User config (read-only to the shell, live) and shell-written state.
//   config: $XDG_CONFIG_HOME/lcars/config.json  — edited by you
//   state:  $XDG_STATE_HOME/lcars/state.json    — written by the shell
// Defaults are the property declarations below, so missing keys are fine.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/lcars"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/lcars"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/lcars"

    // ---- config (see PLAN.md → Configuration file) ------------------------
    readonly property real uiScale: cfg.uiScale > 0 ? cfg.uiScale : 1.0
    readonly property string primaryScreen: cfg.primaryScreen
    readonly property var screens: cfg.screens          // { "<output>": { wallpaper: "<id>" } }
    readonly property string wallpaperMode: cfg.wallpaper.mode          // rotate | fixed | starfield
    readonly property int wallpaperIntervalMin: Math.max(1, cfg.wallpaper.intervalMin)
    readonly property string wallpaperFixed: cfg.wallpaper.fixed
    readonly property string autohideMode: cfg.autohide.mode === "hidden" ? "hidden" : "rails"
    // Maximized windows follow the frame animation (true) or resize once at the end/start (false).
    readonly property bool animateWindows: cfg.autohide.animateWindows
    readonly property real terminalHeightRatio: cfg.terminal.heightRatio
    readonly property int panelButtonRadius: cfg.panel.buttonRadius          // logical px, scaled by uiScale at use

    // Per-screen setting with a global fallback: screenValue("DP-3", "wallpaper", "")
    function screenValue(name: string, key: string, fallback: var): var {
        const s = screens ? screens[name] : undefined
        return s && s[key] !== undefined ? s[key] : fallback
    }

    // ---- state ------------------------------------------------------------
    // full | rails | hidden
    readonly property string frameMode: ["full", "rails", "hidden"].includes(st.frameMode) ? st.frameMode : "full"
    function setFrameMode(mode: string): void {
        if (["full", "rails", "hidden"].includes(mode)) st.frameMode = mode
    }
    // Left-column monitor ids, in selection order of the registry (services/Monitors.qml).
    readonly property var monitorIds: Array.isArray(st.monitors) ? st.monitors : ["cpu", "mem", "pwr", "net"]
    function setMonitorIds(ids: var): void { st.monitors = ids }
    // Full ↔ autohide (rails or hidden, per config). From an autohidden frame, back to full.
    function toggleAutohide(): void {
        setFrameMode(frameMode === "full" ? autohideMode : "full")
    }

    FileView {
        id: configFile
        path: root.configDir + "/config.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        JsonAdapter {
            id: cfg
            property real uiScale: 1.0
            property string primaryScreen: ""
            property var screens: ({})
            property JsonObject wallpaper: JsonObject {
                property string mode: "rotate"
                property int intervalMin: 30
                property string fixed: ""
            }
            property JsonObject autohide: JsonObject {
                property string mode: "rails"
                property bool animateWindows: true
            }
            property JsonObject terminal: JsonObject {
                property real heightRatio: 0.5
            }
            property JsonObject panel: JsonObject {
                property int buttonRadius: 5
            }
        }
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/state.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: st
            property string frameMode: "full"
            property var monitors: null
        }
    }
}
