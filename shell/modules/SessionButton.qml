import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars

// SESSION button of the primary screen's top panel (Frame.qml puts it in an Applet). Opens a
// menu under the button with log out, switch user, sleep, reboot and shut down. Each action is
// two-step: the first click arms it (the entry turns into CONFIRM), a second click within 3 s
// runs it. Logout, reboot and shutdown go through KDE's session manager (ksmserver, via the
// org.kde.Shutdown D-Bus service) so applications close cleanly first; sleep is only offered
// when logind reports it can suspend (checked once at startup).
//
// The root is a Button (lcars/Button.qml), so it inherits `label`, `active`, colour
// properties and the `onClicked` handler; the menu itself is a `PopupWindow` child.
// After an action starts the button keeps showing its "…ING…" text (`busyLabel`), since the
// session is about to end.
Button {
    id: root

    // `canSleep` is set by `sleepCheck` below. `armedKey` is the entry waiting for its
    // confirming click, or "". `closedAt` is Date.now() when the popup last closed itself.
    property bool menuOpen: false
    property bool canSleep: false
    property string armedKey: ""
    property string busyLabel: ""
    property real closedAt: 0

    // Menu entries: { key, label, busy (button text while running), command (argv) }.
    // `.filter(…)` drops SLEEP when unsupported; since `canSleep` is read inside the binding,
    // the list is rebuilt when the check finishes.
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
        // don't reopen it from that same click. (The popup grabs input, so that click has
        // already closed it through `onClosed` below, which records `closedAt`.)
        if (Date.now() - closedAt < 300) return
        menuOpen = !menuOpen
    }

    // Two-step action: the first call arms the entry (and starts a 3 s timer that disarms it),
    // a call for the already armed entry runs its command.
    function choose(entry) {
        if (armedKey !== entry.key) { armedKey = entry.key; disarm.restart(); return }
        armedKey = ""
        menuOpen = false
        busyLabel = entry.busy
        runner.command = entry.command
        runner.running = true
    }

    Timer { id: disarm; interval: 3000; onTriggered: root.armedKey = "" }

    // A Quickshell.Io `Process` runs an external program (setting `running` starts it). This one
    // is reused for whichever entry was confirmed; its output is ignored.
    Process {
        id: runner
    }

    // One-shot probe at startup: does logind allow suspend? gdbus prints e.g. "('yes',)".
    // `StdioCollector` gathers stdout and emits `onStreamFinished` at end of output.
    Process {
        id: sleepCheck
        command: ["gdbus", "call", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1", "--method", "org.freedesktop.login1.Manager.CanSuspend"]
        stdout: StdioCollector { onStreamFinished: root.canSleep = text.includes("'yes'") }
    }
    Component.onCompleted: sleepCheck.running = true

    // The drop-down menu: a separate transparent Wayland popup surface positioned relative to
    // the button.
    PopupWindow {
        id: menu
        // Attach to the button's bottom-right corner (`edges`) and let the popup grow
        // downwards and to the left from there (`gravity`): right-aligned under the button.
        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: Theme.gap
        implicitWidth: root.implicitWidth
        implicitHeight: list.implicitHeight
        color: "transparent"
        // Grabs pointer/keyboard input: a click outside the popup (or Esc) closes it.
        grabFocus: true
        // Stays shown while the slide animation is still running.
        visible: progress > 0
        onClosed: { root.menuOpen = false; root.closedAt = Date.now() }

        // 0 = hidden above the edge, 1 = fully shown. Drives the slide. A `Behavior` animates
        // every change of its property: setting `menuOpen` flips this target between 0 and 1
        // and `progress` glides there instead of jumping.
        property real progress: root.menuOpen ? 1 : 0
        Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

        // `clip: true` cuts off the list while it is still above the popup's top edge, so
        // the entries appear to slide out from under the panel.
        Item {
            anchors.fill: parent
            clip: true

            Column {
                id: list
                width: parent.width
                padding: Theme.gap
                spacing: Theme.gap
                y: (menu.progress - 1) * height

                // One slot per entry (`modelData` = the entry object); the Repeater's model
                // is the filtered list, so it also follows `canSleep`.
                Repeater {
                    model: root.entries
                    Item {
                        id: slot
                        required property var modelData
                        width: Math.round(list.width * 0.85)
                        height: Theme.rowHeight
                        x: Math.round((list.width - width) / 2)

                        // Dark backing: the popup is transparent, so the buttons would
                        // otherwise sit directly on the wallpaper / windows.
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
