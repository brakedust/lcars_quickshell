// S7: FileView + JsonAdapter — live-read a user config, write a separate state file.
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    // User-edited config: read + watch, never written by the shell.
    FileView {
        id: configFile
        path: Quickshell.shellDir + "/data/config.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: console.info("S7 config loaded")
        onLoadFailed: err => console.warn("S7 config load failed:", err)

        JsonAdapter {
            id: config
            property real uiScale: 1.0
            property string primaryScreen: ""
            property JsonObject wallpaper: JsonObject {
                property string mode: "fixed"
                property int intervalMin: 60
            }
            onUiScaleChanged: console.info("S7 uiScale =", uiScale)
            onPrimaryScreenChanged: console.info("S7 primaryScreen =", primaryScreen)
        }
    }

    // Shell-written state: separate file, written via writeAdapter().
    FileView {
        id: stateFile
        path: Quickshell.shellDir + "/data/state.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: state
            property bool autohide: false
            property string frameMode: "full"
        }
    }

    Timer {
        interval: 1500; running: true
        onTriggered: {
            console.info("S7 wallpaper.mode =", config.wallpaper.mode, "interval =", config.wallpaper.intervalMin)
            state.autohide = true
            state.frameMode = "rails"
            console.info("S7 state set: autohide=true frameMode=rails")
        }
    }
}
