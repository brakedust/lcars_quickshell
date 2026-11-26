// Phase 0, S1–S4 — "hello bar" for the LCARS Spike session.
// Runs from lcars-spike.service in place of plasmashell. Shows what session it's
// in and offers the only controls that session has: run checks, Konsole, log out.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root
    readonly property string spikeDir: Quickshell.env("LCARS_SPIKE_DIR") || Quickshell.shellDir + "/.."
    property string status: "READY"

    Process {
        id: checks
        command: ["bash", root.spikeDir + "/check.sh"]
        stdout: StdioCollector { onStreamFinished: root.status = text.trim().toUpperCase() }
        onExited: (code, st) => console.info("S1-4 check.sh exited", code)
    }
    Process { id: konsole; command: ["konsole"] }
    Process {
        id: logout
        command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown",
                  "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logout"]
    }

    PanelWindow {
        anchors { top: true; left: true; right: true }
        implicitHeight: 64
        exclusiveZone: 64
        color: "#000000"
        WlrLayershell.layer: WlrLayer.Top

        // elbow-ish left cap + single bar, LCARS spike style
        Rectangle { x: 0; y: 0; width: 220; height: 14; color: "#6D748C" }
        Rectangle { x: 226; y: 0; width: parent.width - 226; height: 14; color: "#9EA5BA" }
        Rectangle { x: 0; y: 0; width: 150; height: 64; color: "#6D748C"; radius: 0 }
        Text { x: 8; y: 36; text: "LCARS SPIKE"; font.family: "Antonio"; font.pixelSize: 20; color: "black" }

        Column {
            x: 170; y: 18
            Text {
                text: "DESKTOP_SESSION " + (Quickshell.env("DESKTOP_SESSION") || "<UNSET>")
                font.family: "Antonio"; font.pixelSize: 16; color: "#37A6D1"
            }
            Text {
                text: root.status
                font.family: "Antonio"; font.pixelSize: 22; color: "#FF977B"
            }
        }

        Row {
            anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 20 }
            spacing: 8
            Repeater {
                model: [
                    { label: "RUN CHECKS", red: false, act: () => { root.status = "RUNNING CHECKS…"; checks.running = true } },
                    { label: "KONSOLE", red: false, act: () => konsole.startDetached() },
                    { label: "LOG OUT", red: true, act: () => logout.running = true }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 130; height: 38
                    color: area.pressed ? "#F3F4F7" : area.containsMouse ? "#2F3749" : "transparent"
                    border.color: modelData.red ? "#E7442A" : "#52596E"; border.width: 1.5
                    Text {
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: parent.modelData.label
                        font.family: "Antonio"; font.pixelSize: 18
                        color: area.pressed ? "black" : parent.modelData.red ? "#E7442A" : "#9EA5BA"
                    }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.modelData.act() }
                }
            }
        }
    }
}
