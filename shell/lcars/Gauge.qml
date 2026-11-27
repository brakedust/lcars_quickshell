import QtQuick

// Segmented horizontal meter (components.svg / desktop-frame.svg readouts):
// `cells` equal cells spanning the width, the first `level` of them lit.
Item {
    id: root

    property real level: 0                      // 0..1
    property int cells: 10
    property color color: Theme.blue
    property color emptyColor: Theme.slate700

    readonly property int lit: Math.round(Math.max(0, Math.min(1, level)) * cells)
    readonly property real cellWidth: (width - (cells - 1) * Theme.meterCellGap) / cells

    implicitWidth: cells * (Theme.meterCellWidth + Theme.meterCellGap) - Theme.meterCellGap
    implicitHeight: Theme.meterCellHeight

    Repeater {
        model: root.cells
        Rectangle {
            required property int index
            x: index * (root.cellWidth + Theme.meterCellGap)
            width: root.cellWidth
            height: root.height
            color: index < root.lit ? root.color : root.emptyColor
        }
    }
}
