import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars

// SESSION (primary screen). Opens a panel under the button with log out, switch
// user, sleep, reboot and shut down. Each action is two-step: the first click
// arms it, a second click within 3 s runs it. Logout, reboot and shutdown go
// through ksmserver so apps close first; sleep is only offered when logind
// reports it can suspend.
Button {
    id: root

    property bool menuOpen: false
    property bool canSleep: false
    property string armedKey: ""
    property string busyLabel: ""
    property real closedAt: 0

    readonly property var entries: [
        { key: "logout", label: "LOG OUT", busy: "LOGGING OUT…", command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown", "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logout"] },
        { key: "switch", label: "SWITCH USER", busy: "SWITCHING…", command: ["gdbus", "call", "--system", "--dest", "org.freedesktop.DisplayManager", "--object-path", "/org/freedesktop/DisplayManager/Seat0", "--method", "org.freedesktop.DisplayManager.Seat.SwitchToGreeter"] },
        { key: "sleep", label: "SLEEP", busy: "SLEEPING…", command: ["systemctl", "suspend"] },
        { key: "reboot", label: "REBOOT", busy: "REBOOTING…", command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown", "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logoutAndReboot"] },
        { key: "shutdown", label: "SHUTDOWN", busy: "SHUTTING DOWN…", command: ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown", "--object-path", "/Shutdown", "--method", "org.kde.Shutdown.logoutAndShutdown"] }
    ].filter(e => e.key !== "sleep" || root.canSleep)

    label: busyLabel !== "" ? busyLabel : "SESSION"
    outlineColor: Theme.coral
    normalColor: Theme.slate900
    normalTextColor: Theme.coral
    active: menuOpen || busyLabel !== ""
    onClicked: {
        // Pressing the button while the panel is open first dismisses it (outside click);
        // don't reopen it from that same click.
        if (Date.now() - closedAt < 300) return
        menuOpen = !menuOpen
    }

    function choose(entry) {
        if (armedKey !== entry.key) { armedKey = entry.key; disarm.restart(); return }
        armedKey = ""
        menuOpen = false
        busyLabel = entry.busy
        runner.command = entry.command
        runner.running = true
    }

    Timer { id: disarm; interval: 3000; onTriggered: root.armedKey = "" }

    Process {
        id: runner
    }

    Process {
        id: sleepCheck
        command: ["gdbus", "call", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1", "--method", "org.freedesktop.login1.Manager.CanSuspend"]
        stdout: StdioCollector { onStreamFinished: root.canSleep = text.includes("'yes'") }
    }
    Component.onCompleted: sleepCheck.running = true

    PopupWindow {
        id: menu
        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: Theme.gap
        implicitWidth: root.implicitWidth
        implicitHeight: list.implicitHeight
        color: "transparent"
        grabFocus: true
        visible: progress > 0
        onClosed: { root.menuOpen = false; root.closedAt = Date.now() }

        // 0 = hidden above the edge, 1 = fully shown. Drives the slide.
        property real progress: root.menuOpen ? 1 : 0
        Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

        Item {
            anchors.fill: parent
            clip: true

            Column {
                id: list
                width: parent.width
                padding: Theme.gap
                spacing: Theme.gap
                y: (menu.progress - 1) * height

                Repeater {
                    model: root.entries
                    Item {
                        id: slot
                        required property var modelData
                        width: Math.round(list.width * 0.85)
                        height: Theme.rowHeight
                        x: Math.round((list.width - width) / 2)

                        Rectangle {
                            anchors.fill: parent
                            color: Qt.rgba(0, 0, 0, 0.5)
                        }

                        Button {
                            anchors.fill: parent
                            label: root.armedKey === slot.modelData.key ? "CONFIRM" : slot.modelData.label
                            labelSize: Theme.fontBody
                            outlineColor: Theme.coral
                            normalTextColor: Theme.coral
                            active: root.armedKey === slot.modelData.key
                            onClicked: root.choose(slot.modelData)
                        }
                    }
                }
            }
        }
    }
}
