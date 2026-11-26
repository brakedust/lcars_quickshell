// S13: inside a nested KWin with its own D-Bus session, can Quickshell own
// org.freedesktop.Notifications and draw an LCARS-style popup?
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick

ShellRoot {
    id: root
    property var last: null

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        onNotification: n => {
            n.tracked = true
            root.last = n
            console.info("S13 notification:", n.appName, "|", n.summary, "|", n.body, "| urgency", n.urgency)
        }
    }

    Component.onCompleted: console.info("S13 shell up on", Quickshell.screens.length, "screen(s):",
                                        Quickshell.screens.map(s => s.name + " " + s.width + "x" + s.height + " @" + s.devicePixelRatio))

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; right: true }
            margins { top: 20; right: 20 }
            implicitWidth: 420
            implicitHeight: 130
            exclusiveZone: 0
            color: "transparent"
            visible: root.last !== null
            WlrLayershell.layer: WlrLayer.Overlay

            Rectangle { anchors.fill: parent; color: "#000000" }
            Rectangle { x: 0; y: 0; width: 14; height: parent.height; radius: 7; color: "#6D748C" }
            Rectangle { x: 0; y: 0; width: 220; height: 22; radius: 7; color: "#6D748C" }
            Rectangle { x: 226; y: 0; width: 194; height: 22; color: "#9EA5BA" }
            Text { x: 22; y: 2; text: root.last ? root.last.appName.toUpperCase() : ""; font.family: "Antonio"; font.pixelSize: 16; color: "black" }
            Text { x: 28; y: 34; text: root.last ? root.last.summary.toUpperCase() : ""; font.family: "Antonio"; font.pixelSize: 26; color: "#FF977B" }
            Text { x: 28; y: 72; width: 380; wrapMode: Text.Wrap; text: root.last ? root.last.body.toUpperCase() : ""; font.family: "Antonio"; font.pixelSize: 16; color: "#9EA5BA" }
        }
    }
}
