// S9: does QMLTermWidget (qmltermwidget package) work inside Quickshell?
import Quickshell
import Quickshell.Wayland
import QtQuick
import QMLTermWidget

ShellRoot {
    PanelWindow {
        id: win
        anchors { bottom: true; right: true }
        margins { bottom: 80; right: 20 }
        implicitWidth: 900
        implicitHeight: 420
        exclusiveZone: 0
        color: "#000000"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle { anchors.fill: parent; color: "transparent"; border.color: "#6D748C"; border.width: 2 }

        QMLTermWidget {
            id: term
            anchors.fill: parent
            anchors.margins: 8
            font.family: "DejaVu Sans Mono"
            font.pointSize: 11
            colorScheme: "WhiteOnBlack"
            session: QMLTermSession {
                id: sess
                initialWorkingDirectory: "$HOME"
                onTitleChanged: console.info("S9 title ->", title)
                onFinished: console.info("S9 session finished")
            }
            Component.onCompleted: {
                console.info("S9 color schemes:", availableColorSchemes)
                sess.startShellProgram()
                forceActiveFocus()
            }
        }

        Timer {
            id: step1; interval: 1500; running: true
            onTriggered: {
                console.info("S9 shellProgram:", sess.shellProgram, "| cwd:", sess.currentDir)
                sess.sendText("echo S9-TERMINAL-OK $SHELL; tput cols; tput lines; echo CLICK HERE AND TYPE TO TEST KEYBOARD INPUT\n")
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 1200
            onTriggered: console.info("S9 while sleeping: foreground =", sess.foregroundProcessName,
                                      "| hasActiveProcess =", sess.hasActiveProcess, "| title =", sess.title)
        }
    }
}
