// S10 + S11: layer-shell keyboard focus on KWin, key-release detection after a
// global shortcut (hold-to-peek), slide-in animation, and an input mask.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root
    property bool shown: false
    // Stays true until the slide-out animation has finished, so the surface
    // isn't unmapped mid-animation (fix for the jerky slide-out).
    property bool mapped: false
    property bool peekMode: false      // true = hide on key release
    property string lastEvents: "WAITING FOR INPUT"

    function log(msg) {
        console.info("S10", msg)
        lastEvents = (msg + "\n" + lastEvents).split("\n").slice(0, 8).join("\n")
    }

    PanelWindow {
        id: win
        anchors { top: true; left: true; right: true }
        implicitHeight: 320
        exclusiveZone: 0
        color: "transparent"
        visible: root.mapped
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // Only the sliding panel takes clicks; the transparent rest passes through.
        mask: Region { item: panel }

        Rectangle {
            id: panel
            width: parent.width * 0.6
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.shown ? 0 : -height
            Behavior on y {
                NumberAnimation {
                    id: slide; duration: 220; easing.type: Easing.OutCubic
                    onRunningChanged: if (!running && !root.shown) root.mapped = false
                }
            }
            color: "#000000"
            border.color: "#6D748C"; border.width: 3

            Rectangle { width: parent.width; height: 14; color: "#9EA5BA" }
            Text {
                x: 24; y: 28
                text: root.peekMode ? "S10 PEEK · RELEASE THE KEYS TO HIDE" : "S10/S11 TOGGLE · ESC OR CLICK HERE TO HIDE"
                font.family: "Antonio"; font.pixelSize: 30; color: "#FF977B"
            }
            Text {
                x: 24; y: 80
                text: root.lastEvents
                font.family: "DejaVu Sans Mono"; font.pixelSize: 15; color: "#9EA5BA"
            }
            MouseArea { anchors.fill: parent; onClicked: { root.log("click inside panel"); root.shown = false } }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => {
                    root.log("press   key=" + e.key + " mods=" + e.modifiers + (e.isAutoRepeat ? " (repeat)" : ""))
                    if (e.key === Qt.Key_Escape) root.shown = false
                }
                Keys.onReleased: e => {
                    if (e.isAutoRepeat) return
                    root.log("release key=" + e.key + " mods=" + e.modifiers)
                    if (root.peekMode) root.shown = false
                }
            }
        }
        onVisibleChanged: if (visible) keys.forceActiveFocus()
    }

    IpcHandler {
        target: "s10"
        function peek(): void { root.peekMode = true; root.mapped = true; root.shown = true; root.log("ipc peek") }
        function toggle(): void {
            root.peekMode = false
            if (!root.shown) root.mapped = true
            root.shown = !root.shown
            root.log("ipc toggle -> " + root.shown)
        }
    }
}
