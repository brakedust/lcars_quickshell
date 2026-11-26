import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars

// Two-step logout: first click arms, second click within 3 s logs out via
// ksmserver. Logging out takes a few seconds while apps close, so show progress.
Button {
    id: root

    property bool armed: false
    property bool loggingOut: false

    label: loggingOut ? "LOGGING OUT…" : armed ? "CONFIRM" : "SESSION"
    alert: true
    active: armed || loggingOut
    onClicked: {
        if (loggingOut) return
        if (armed) { logout.running = true; armed = false; loggingOut = true }
        else { armed = true; disarm.restart() }
    }

    Timer { id: disarm; interval: 3000; onTriggered: root.armed = false }
    Process {
        id: logout
        command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown",
                  "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logout"]
    }
}
