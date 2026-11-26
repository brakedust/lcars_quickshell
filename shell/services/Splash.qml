import Quickshell
import Quickshell.Io
import QtQuick

// Tells Plasma's splash screen (ksplashqml) that the desktop is ready.
// plasmashell normally does this; without it the splash waits ~30 s
// (found in spike S1–S4). Only calls KSplash if it is already running —
// --auto-start=no makes sure we never D-Bus-activate it ourselves.
Item {
    id: root

    function report(): void {
        if (!proc.running) proc.running = true
    }

    Process {
        id: proc
        command: ["sh", "-c",
            "if busctl --user status org.kde.KSplash >/dev/null 2>&1; then " +
            "busctl --user --auto-start=no call org.kde.KSplash /KSplash org.kde.KSplash setStage s desktop " +
            "&& echo 'reported stage desktop'; else echo 'ksplash not running'; fi"]
        stdout: StdioCollector { onStreamFinished: console.info("splash:", text.trim()) }
    }
}
