import Quickshell
import Quickshell.Io
import QtQuick

// Tells Plasma's splash screen (ksplashqml) that the desktop is ready.
// plasmashell normally does this; without it the splash waits ~30 s
// (found in spike S1–S4). Only calls KSplash if it is already running —
// --auto-start=no makes sure we never D-Bus-activate it ourselves.
//
// Unlike the other files in services/, this is NOT a singleton: it is an ordinary
// (invisible) Item that shell.qml instantiates once as `Splash { id: splash }` and
// calls `splash.report()` on startup. Calling it again is harmless: a new run
// starts only if the previous one has finished.
Item {
    id: root

    function report(): void {
        if (!proc.running) proc.running = true
    }

    // Process runs an external command; setting `running` to true starts it (it
    // flips back to false when the command exits). The shell snippet below first
    // checks that KSplash owns its D-Bus name (busctl --user status), and only then
    // calls its setStage method with the string "desktop"; the echoes say which
    // branch ran. The snippet is built from concatenated string pieces.
    Process {
        id: proc
        command: ["sh", "-c",
            "if busctl --user status org.kde.KSplash >/dev/null 2>&1; then " +
            "busctl --user --auto-start=no call org.kde.KSplash /KSplash org.kde.KSplash setStage s desktop " +
            "&& echo 'reported stage desktop'; else echo 'ksplash not running'; fi"]
        // StdioCollector gathers the command's whole stdout; onStreamFinished fires
        // at end of output, with the text in `text`. Here it is only logged.
        stdout: StdioCollector { onStreamFinished: console.info("splash:", text.trim()) }
    }
}
