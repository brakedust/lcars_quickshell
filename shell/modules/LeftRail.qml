import QtQuick
import qs.lcars
import qs.services

// Left rail in Rails mode: thin strips with a blue AUTOHIDE toggle. Clicking it
// brings the full frame back.
Item {
    id: rail
    // The left window starts below the top edge's exclusive zone, which is
    // frameEdgeHeight in full mode but railZone here. Offset by the difference
    // so the block lands where the full-mode AUTOHIDE button is.
    readonly property int toggleY: Theme.autohideY(Monitors.count) + Theme.frameEdgeHeight - Theme.railZone
    // Blocks start and stop one gap away from the top and bottom elbows.
    readonly property int upperEnd: toggleY - Theme.gap
    readonly property int whiteHeight: (upperEnd - 2 * Theme.gap) * 0.68

    Rectangle {
        y: Theme.gap
        width: Theme.railThickness
        height: rail.whiteHeight
        color: Theme.white
    }
    Rectangle {
        y: Theme.gap + rail.whiteHeight + Theme.gap
        width: Theme.railThickness
        height: rail.upperEnd - y
        color: Theme.slate300
    }
    Rectangle {
        id: toggle
        y: rail.toggleY
        width: Theme.railThickness
        height: Theme.keypadCellHeight
        color: area.containsMouse ? Theme.slate100 : Theme.blue
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Config.toggleAutohide()
        }
    }
    Rectangle {
        y: toggle.y + toggle.height + Theme.gap
        width: Theme.railThickness
        height: rail.height - Theme.gap - y
        color: Theme.slate700
    }
}
