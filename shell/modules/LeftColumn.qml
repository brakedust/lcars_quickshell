import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Left column of the primary screen's frame (mockups/ver03/desktop-frame.svg).
// Phase 2 fills the structure; readouts arrive in Phase 4, the desktops keypad
// in Phase 7. The AUTOHIDE toggle is live.
Item {
    id: root

    signal galleryRequested

    // Placeholder readout panel: label left, value right.
    component Readout: Rectangle {
        property string label
        property string value: "—"
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.readoutHeight
        color: Theme.slate900
        Label {
            x: Theme.labelPadding; y: Theme.labelPadding
            text: parent.label; size: Theme.fontBody
        }
        Label {
            anchors { right: parent.right; rightMargin: Theme.labelPadding; top: parent.top; topMargin: Theme.labelPadding / 2 }
            text: parent.value; color: Theme.coral; size: Theme.fontValue
        }
    }

    ColumnLayout {
        anchors { fill: parent; topMargin: Theme.gap; bottomMargin: Theme.gap; rightMargin: Theme.columnZone - Theme.columnWidth }
        spacing: Theme.gap

        // System monitors (filled in Phase 4).
        RowLayout {
            spacing: Theme.gap
            Layout.fillWidth: true
            // Fixed height, not fillHeight: a stretching child makes the whole
            // row stretch, which pushed the monitors down the column.
            Rectangle { Layout.preferredWidth: Theme.stripWidth; Layout.preferredHeight: monitors.implicitHeight; color: Theme.white }
            ColumnLayout {
                id: monitors
                spacing: Theme.gap
                Layout.fillWidth: true
                Readout { label: "CPU" }
                Readout { label: "MEM" }
                Readout { label: "PWR" }
                Readout { label: "NET" }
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
            cornerRadius: Theme.px(Config.barButtonRadius, 0)
            onClicked: Config.toggleAutohide()
        }

        Button {
            Layout.fillWidth: true
            implicitHeight: Theme.keypadCellHeight
            label: "GALLERY"
            labelSize: Theme.fontBody
            cornerRadius: Theme.px(Config.barButtonRadius, 0)
            onClicked: root.galleryRequested()
        }

        RowLayout {
            spacing: Theme.gap
            Layout.fillWidth: true
            Layout.fillHeight: true
            Rectangle { Layout.preferredWidth: Theme.stripWidth; Layout.fillHeight: true; color: Theme.slate700 }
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
