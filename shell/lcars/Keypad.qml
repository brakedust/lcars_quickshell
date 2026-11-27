import QtQuick

// Grid of small LCARS buttons (desktops, quick actions), with a vertical strip
// on the left like the mockups. Not used by the frame yet (the desktops keypad is
// planned for Phase 7); the Gallery shows it.
//
// QML primer: `signal activated(int index)` declares an event other code can react
// to with a handler named `onActivated: ...`. `Grid` places its children in rows and
// columns. A `Repeater` with a `delegate:` makes one Button per entry of `model`;
// inside the delegate, `required property` lines receive that entry's data
// (`modelData` is the label string, `index` its position).
Item {
    id: root

    property var labels: ["1", "2", "3", "4", "5", "6"]   // button captions, in order
    property int columns: 2
    property int current: -1                              // highlighted button; -1 = none
    property bool strip: true                             // draw the coloured strip on the left
    property color stripColor: Theme.slate300

    // Emitted when a button is clicked, with its position in `labels`.
    signal activated(int index)

    // Strip width plus two gaps (before and after it) plus the grid's own size.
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
