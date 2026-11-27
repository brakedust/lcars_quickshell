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

    ColumnLayout {
        anchors { fill: parent; topMargin: Theme.gap; bottomMargin: Theme.gap; rightMargin: Theme.columnZone - Theme.columnWidth }
        spacing: Theme.gap

        // System monitors (services/Monitors.qml; chosen in the LCARS MONITORS picker).
        RowLayout {
            visible: Monitors.count > 0
            spacing: Theme.gap
            Layout.fillWidth: true
            // Fixed height, not fillHeight: a stretching child makes the whole
            // row stretch, which pushed the monitors down the column.
            Rectangle { Layout.preferredWidth: Theme.leftRailWidth; Layout.preferredHeight: monitors.implicitHeight; color: Theme.white }
            ColumnLayout {
                id: monitors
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

        RowLayout {
            spacing: Theme.gap
            Layout.fillWidth: true
            Layout.fillHeight: true
            Rectangle { Layout.preferredWidth: Theme.leftRailWidth; Layout.fillHeight: true; color: Theme.slate700 }
            ColumnLayout {
                spacing: Theme.gap
                Layout.fillWidth: true
                Layout.fillHeight: true
                Box {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.keypadCellHeight
                    label: "47-185"
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.slate900
                    opacity: 0.45
                    Label {
                        anchors { right: parent.right; bottom: parent.bottom; margins: Theme.labelPadding }
                        text: "26-217"; color: Theme.slate700; size: Theme.fontLabel
                    }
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
