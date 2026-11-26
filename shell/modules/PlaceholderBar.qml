import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars

// Phase 1 stand-in for the real frame (Phase 2): one top FrameEdge on the
// primary screen with the only controls the bare LCARS session needs.
PanelWindow {
    id: root

    signal toggleGallery
    property bool galleryOpen: false

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.frameEdgeHeight
    exclusiveZone: implicitHeight
    color: Theme.black
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-frame"

    Process { id: konsole; command: ["konsole"] }
    Process {
        id: logout
        command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown",
                  "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logout"]
    }

    FrameEdge {
        anchors.fill: parent
        edge: "top"
        elbowLabel: "LCARS 01"

        Label { text: "LCARS · PHASE 1 FOUNDATIONS"; color: Theme.blue; size: Theme.fontItem }
        Item { Layout.fillWidth: true }
        Button {
            label: "GALLERY"
            active: root.galleryOpen
            onClicked: root.toggleGallery()
        }
        Button { label: "KONSOLE"; onClicked: konsole.startDetached() }
        Button {
            id: session
            // Two-step: first click arms, second click within 3 s logs out.
            // ksmserver takes a few seconds to close apps, so show progress.
            property bool armed: false
            property bool loggingOut: false
            label: loggingOut ? "LOGGING OUT…" : armed ? "CONFIRM" : "LOG OUT"
            alert: true
            active: armed || loggingOut
            onClicked: {
                if (loggingOut) return
                if (armed) { logout.running = true; armed = false; loggingOut = true }
                else { armed = true; disarm.restart() }
            }
            Timer { id: disarm; interval: 3000; onTriggered: session.armed = false }
        }
    }
}
