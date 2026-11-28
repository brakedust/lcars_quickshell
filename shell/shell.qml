import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars
import qs.dev
import qs.modules
import qs.services

// LCARS shell entry point (`qs -c lcars` once installed, or `qs -p <repo>/shell`).
//
// Quickshell loads this file as the whole desktop shell. It only wires things
// together; the real work lives elsewhere:
//   qs.lcars      reusable widgets and the Theme (palette, metrics, fonts)
//   qs.modules    the screen-level pieces: Frame, Wallpaper, launcher, popups ...
//   qs.services   global singletons for data and state (Config, SystemStats ...)
//   qs.dev        development-only windows (the component Gallery)
// (`qs.<dir>` imports every .qml file in <dir> of this shell as a type of the
// same name; singletons in qs.services are then reachable by file name.)
//
// What is created here:
//   * per screen: a Wallpaper and a Frame (the LCARS rails/panels/elbows);
//   * on the primary screen only: notification popups, the launcher and the
//     switcher overlays;
//   * on demand: the Gallery, MonitorPicker and ConfigWindow tool windows (LazyLoader);
//   * IpcHandlers, i.e. commands for scripts and keyboard shortcuts, run as
//     `qs ipc -c lcars call <target> <function> [args]`, e.g.
//     `qs ipc -c lcars call launcher toggle` (KWin shortcuts use these because
//     Quickshell's GlobalShortcut only works on Hyprland).
//
// ShellRoot is Quickshell's required root object: a non-visual container that
// owns the windows declared inside it (every child is created at startup).
ShellRoot {
    // `id` gives this object a name that other code in this file can refer to.
    id: root

    // Primary screen: config.primaryScreen by output name, else the first screen.
    // A `readonly property` whose value is an expression is a binding: QML
    // re-evaluates it automatically whenever anything it reads changes (here the
    // screen list or the config file), so it never needs manual refreshing.
    // (`=>` is a JS arrow function; `??` means "if null/undefined, use this".)
    readonly property string primaryName: {
        const names = Quickshell.screens.map(s => s.name)
        return names.includes(Config.primaryScreen) ? Config.primaryScreen : (names[0] ?? "")
    }
    readonly property ShellScreen primaryScreen: Quickshell.screens.find(s => s.name === primaryName) ?? null

    // config.json uiScale drives every Theme metric (re-applied when it changes).
    // A Binding object feeds Config.uiScale into the Theme singleton's own
    // `uiScale` property. An IPC override (theme setScale, below) sticks only
    // until the config value changes again.
    Binding { target: Theme; property: "uiScale"; value: Config.uiScale }

    // Splash is a plain component (not a singleton) that tells Plasma's splash
    // screen the desktop is up. Component.onCompleted runs once everything above
    // is created.
    Splash { id: splash }
    Component.onCompleted: splash.report()

    // Variants creates one copy of its child for every entry in `model`; inside
    // each copy the attached `modelData` property is that entry (a ShellScreen
    // here). Screens that are plugged or unplugged add or remove copies live.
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

    // LazyLoader instantiates its child only while `active` is true and destroys
    // it again when false, so a closed tool window costs nothing. Closing the
    // window itself (its X button) hides it without touching the flag, so
    // onVisibleChanged resets the flag; otherwise the next "open" would be a no-op.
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

    LazyLoader {
        active: Overlays.configOpen
        ConfigWindow {
            onVisibleChanged: if (!visible) Overlays.configOpen = false
        }
    }

    // Also instantiates the Notifications singleton (the D-Bus server).
    // (Singletons are created lazily on first use, so something must touch it.)
    NotificationPopups { screen: root.primaryScreen }

    // Full-area overlays; each shows itself while its Overlays.*Open flag is set.
    Launcher { screen: root.primaryScreen }
    Switcher { screen: root.primaryScreen }

    // Each IpcHandler exposes its functions under `target` to `qs ipc ... call`.
    // Parameter/return types are required (and checked) so the CLI can parse
    // arguments. Frame mode is full | rails | hidden (see services/Config.qml).
    IpcHandler {
        target: "frame"
        function setMode(mode: string): void { Config.setFrameMode(mode) }
        function mode(): string { return Config.frameMode }
        function toggleAutohide(): void { Config.toggleAutohide() }
    }

    // Floating tool windows: the flags live in Overlays and the LazyLoaders above react.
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

    IpcHandler {
        target: "config"
        function toggle(): void { Overlays.configOpen = !Overlays.configOpen }
        function open(): void { Overlays.configOpen = true }
        function close(): void { Overlays.configOpen = false }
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
    // `false` = soft reload: re-read the QML but reuse existing windows where possible.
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
