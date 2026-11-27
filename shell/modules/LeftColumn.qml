import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Left column of the primary screen's frame (mockups/ver03/desktop-frame.svg):
// the left rail (vertical segments, Theme.leftRailWidth wide) beside the left
// panel (monitors, keypad). AUTOHIDE spans both. Rails mode shows LeftRail.
// Readouts are live (Phase 4); the desktops keypad arrives in Phase 7.
Item {
    id: root

    // The service polls only while a column exists.
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    // Left rail: one segment beside each applet (white beside the monitors, slate
    // beside the keypad area); AUTOHIDE is an applet without a segment because
    // the button itself spans rail and panel.
    Rail {
        vertical: true
        appletPanel: panel
        x: 0
        y: panel.y
        width: Theme.leftRailWidth
        height: panel.height
    }

    ColumnLayout {
        id: panel
        anchors { fill: parent; topMargin: Theme.gap; bottomMargin: Theme.gap; rightMargin: Theme.columnZone - Theme.columnWidth }
        spacing: Theme.gap

        readonly property int panelInset: Theme.leftRailWidth + Theme.gap

        // System monitors (services/Monitors.qml; chosen in the LCARS MONITORS picker).
        Applet {
            vertical: true
            visible: Monitors.count > 0
            segmentColor: Theme.white
            Layout.leftMargin: panel.panelInset
            ColumnLayout {
                spacing: Theme.gap
                Layout.fillWidth: true
                Repeater {
                    model: Monitors.selected
                    MonitorReadout {
                        required property string modelData
                        monitorId: modelData
                        Layout.fillWidth: true
                    }
                }
            }
        }

        // Spans the left rail and the panel, so no rail segment of its own.
        Applet {
            vertical: true
            margin: 0
            segmentColor: "transparent"
            Button {
                Layout.fillWidth: true
                implicitHeight: Theme.keypadCellHeight
                label: "AUTOHIDE"
                labelSize: Theme.fontBody
                primary: true
                primaryColor: Theme.blue
                activeColor: Theme.blue
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                onClicked: Config.toggleAutohide()
            }
        }

        Applet {
            vertical: true
            segmentColor: Theme.slate700
            Layout.leftMargin: panel.panelInset
            Layout.fillHeight: true
            Box {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.keypadCellHeight
                label: "47-185"
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: Theme.gap
                color: Theme.slate900
                opacity: 0.45
                Label {
                    anchors { right: parent.right; bottom: parent.bottom; margins: Theme.labelPadding }
                    text: "26-217"; color: Theme.slate700; size: Theme.fontLabel
                }
            }
        }
    }

    // Vertical hairline separating the column from the application area.
    Rectangle {
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: Math.ceil(Theme.borderWidth)
        color: Theme.hairline
    }
}
