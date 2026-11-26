import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Left rail in Rails mode: thin strips with a blue AUTOHIDE indicator.
// Clicking the indicator returns to the full frame.
Item {
    ColumnLayout {
        width: Theme.railThickness
        height: parent.height
        spacing: Theme.gap
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: parent.height * 0.3; color: Theme.white }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: parent.height * 0.14; color: Theme.slate300 }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.px(44)
            color: area.containsMouse ? Theme.slate100 : Theme.blue
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Config.setFrameMode("full")
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; color: Theme.slate700 }
    }
}
