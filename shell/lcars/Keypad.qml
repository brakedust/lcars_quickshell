import QtQuick

// Grid of small LCARS buttons (desktops, quick actions), with a vertical strip
// on the left like the mockups.
Item {
    id: root

    property var labels: ["1", "2", "3", "4", "5", "6"]
    property int columns: 2
    property int current: -1
    property bool strip: true
    property color stripColor: Theme.slate300

    signal activated(int index)

    implicitWidth: (strip ? Theme.leftRailWidth + Theme.gap * 2 : 0) + grid.implicitWidth
    implicitHeight: grid.implicitHeight

    Rectangle {
        visible: root.strip
        width: Theme.leftRailWidth
        height: parent.height
        color: root.stripColor
    }

    Grid {
        id: grid
        x: root.strip ? Theme.leftRailWidth + Theme.gap * 2 : 0
        columns: root.columns
        spacing: Theme.gap

        Repeater {
            model: root.labels
            delegate: Button {
                required property var modelData
                required property int index
                implicitWidth: Theme.keypadCellWidth
                implicitHeight: Theme.keypadCellHeight
                label: modelData
                labelSize: Theme.fontBody
                active: index === root.current
                onClicked: root.activated(index)
            }
        }
    }
}
