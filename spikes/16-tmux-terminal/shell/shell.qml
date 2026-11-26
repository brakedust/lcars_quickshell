// S16: QMLTermWidget running tmux (attach-or-create) — does the session survive a reload?
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QMLTermWidget

ShellRoot {
    id: root
    property int termWidth: 900
    readonly property string marker: "S16 RELOAD 1"

    PanelWindow {
        anchors { bottom: true; right: true }
        margins { bottom: 80; right: 20 }
        implicitWidth: root.termWidth
        implicitHeight: 420
        exclusiveZone: 0
        color: "#000000"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle { anchors.fill: parent; color: "transparent"; border.color: "#6D748C"; border.width: 2 }
        Text { x: 10; y: 4; text: root.marker; font.family: "Antonio"; font.pixelSize: 14; color: "#FF977B" }

        QMLTermWidget {
            id: term
            anchors { fill: parent; margins: 8; topMargin: 22 }
            font.family: "DejaVu Sans Mono"
            font.pointSize: 11
            colorScheme: "WhiteOnBlack"
            session: QMLTermSession {
                id: sess
                initialWorkingDirectory: "$HOME"
                onTitleChanged: console.info("S16 title ->", title)
                onFinished: console.info("S16 session finished (tmux client exited)")
            }
            Component.onCompleted: {
                sess.setShellProgram("tmux")
                sess.setArgs(["-L", "lcars-spike", "-f", Quickshell.shellDir + "/tmux.conf",
                              "new-session", "-A", "-s", "s16"])
                sess.startShellProgram()
                console.info("S16 started:", sess.shellProgram, "| marker:", root.marker)
                forceActiveFocus()
            }
        }
        Timer {
            interval: 2000; running: true
            onTriggered: console.info("S16 after start: foreground =", sess.foregroundProcessName,
                                      "| title =", sess.title, "| hasActiveProcess =", sess.hasActiveProcess)
        }
    }

    IpcHandler {
        target: "s16"
        function type(text: string): void { sess.sendText(text + "\n") }
        function setWidth(w: int): void { root.termWidth = w; console.info("S16 width ->", w) }
    }
}
