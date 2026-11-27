import QtQuick

// Segmented horizontal meter (components.svg / desktop-frame.svg readouts):
// `cells` equal cells spanning the width, the first `level` of them lit.
//
// QML primer: `Item` is the invisible base type (position and size, no drawing).
// A `Repeater` creates one copy of its child component per entry of its `model`;
// with an integer model it makes that many copies, and each copy learns its
// position through `required property int index`. Everything here is a binding,
// so the meter redraws itself when `level`, `cells` or the width change.
Item {
    id: root

    property real level: 0                      // 0..1
    property int cells: 10
    property color color: Theme.blue
    property color emptyColor: Theme.slate700

    // Number of lit cells: level clamped to 0..1, scaled to the cell count, rounded.
    readonly property int lit: Math.round(Math.max(0, Math.min(1, level)) * cells)
    // Width of one cell so that all cells plus the gaps between them fill the item exactly.
    readonly property real cellWidth: (width - (cells - 1) * Theme.meterCellGap) / cells

    // Preferred size when the user sets none: cells at their themed size.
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
