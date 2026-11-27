import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars
import qs.dev
import qs.modules
import qs.services

// LCARS shell entry point (`qs -c lcars` once installed, or `qs -p <repo>/shell`).
ShellRoot {
    id: root

    // Primary screen: config.primaryScreen by output name, else the first screen.
    readonly property string primaryName: {
        const names = Quickshell.screens.map(s => s.name)
        return names.includes(Config.primaryScreen) ? Config.primaryScreen : (names[0] ?? "")
    }
    readonly property ShellScreen primaryScreen: Quickshell.screens.find(s => s.name === primaryName) ?? null

    // config.json uiScale drives every Theme metric (re-applied when it changes).
    Binding { target: Theme; property: "uiScale"; value: Config.uiScale }

    Splash { id: splash }
    Component.onCompleted: splash.report()

    Variants {
        model: Quickshell.screens
        Wallpaper {
            screenIndex: Quickshell.screens.indexOf(modelData)
        }
    }

    Variants {
        model: Quickshell.screens
        Frame {
            primary: modelData.name === root.primaryName
        }
    }

    LazyLoader {
        active: Overlays.galleryOpen
        Gallery {
            onVisibleChanged: if (!visible) Overlays.galleryOpen = false
        }
    }

    LazyLoader {
        active: Overlays.monitorsOpen
        MonitorPicker {
            onVisibleChanged: if (!visible) Overlays.monitorsOpen = false
        }
    }

    // Also instantiates the Notifications singleton (the D-Bus server).
    NotificationPopups { screen: root.primaryScreen }

    Launcher { screen: root.primaryScreen }
    Switcher { screen: root.primaryScreen }

    IpcHandler {
        target: "frame"
        function setMode(mode: string): void { Config.setFrameMode(mode) }
        function mode(): string { return Config.frameMode }
        function toggleAutohide(): void { Config.toggleAutohide() }
    }

    IpcHandler {
        target: "gallery"
        function toggle(): void { Overlays.galleryOpen = !Overlays.galleryOpen }
        function open(): void { Overlays.galleryOpen = true }
        function close(): void { Overlays.galleryOpen = false }
    }

    IpcHandler {
        target: "monitors"
        function toggle(): void { Overlays.monitorsOpen = !Overlays.monitorsOpen }
        function open(): void { Overlays.monitorsOpen = true }
        function close(): void { Overlays.monitorsOpen = false }
        function selected(): string { return Monitors.selected.join(",") }
        // Scripting: `qs ipc -c lcars call monitors set cpu,gpu,disk`
        function set(ids: string): void { Config.setMonitorIds(ids.split(",").filter(i => i !== "")) }
    }

    // Meta+Space (session/lcars-launcher.desktop) and the ACCESS elbow.
    IpcHandler {
        target: "launcher"
        function toggle(): void { Overlays.setLauncher(!Overlays.launcherOpen) }
        function open(): void { Overlays.setLauncher(true) }
        function close(): void { Overlays.setLauncher(false) }
    }

    // Meta+X (session/lcars-switcher.desktop).
    IpcHandler {
        target: "switcher"
        function toggle(): void { Overlays.setSwitcher(!Overlays.switcherOpen) }
        function open(): void { Overlays.setSwitcher(true) }
        function close(): void { Overlays.setSwitcher(false) }
    }

    // Dev fallback: live reload occasionally misses an edit (seen in S6 and Phase 1).
    IpcHandler {
        target: "shell"
        function reload(): void { Quickshell.reload(false) }
    }

    IpcHandler {
        target: "theme"
        // Temporary override; config.json uiScale wins again when it changes.
        function setScale(scale: real): void { Theme.uiScale = scale }
        function scale(): real { return Theme.uiScale }
    }
}
