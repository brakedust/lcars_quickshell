import QtQuick
import QtQuick.Shapes

// L-shaped LCARS corner. Geometry is drawn for `corner: "topLeft"` and
// mirrored for the other three corners, the same way mockups/ver03/components.svg
// reuses one path.
//
//   ┌────────────── horizontal arm (armThickness) ─┐
//   │  ╭─────────────────────────────────────────────┘
//   │  │ inner radius
//   │  │
//   └──┘ vertical arm (columnWidth)
Item {
    id: root

    property string corner: "topLeft"          // topLeft | topRight | bottomLeft | bottomRight
    property color color: Theme.slate500
    property int columnWidth: Theme.columnWidth
    property int armThickness: Theme.railThickness
    property int outerRadius: Theme.elbowOuterRadius
    property int innerRadius: Theme.elbowInnerRadius
    property string label: ""
    property color labelColor: Theme.black

    implicitWidth: columnWidth + Theme.elbowArm
    implicitHeight: Theme.frameEdgeHeight - 2

    readonly property bool flipX: corner === "topRight" || corner === "bottomRight"
    readonly property bool flipY: corner === "bottomLeft" || corner === "bottomRight"

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.flipX ? -1 : 1
            yScale: root.flipY ? -1 : 1
        }

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg {
                // topLeft orientation; see mockups/ver03/components.svg #elbow
                path: {
                    const w = root.width, h = root.height
                    const vw = root.columnWidth, t = root.armThickness
                    const R = Math.min(root.outerRadius, vw, h)
                    const r = Math.max(0, Math.min(root.innerRadius, w - vw, h - t))
                    return `M0,${h} L0,${R} A${R},${R} 0 0 1 ${R},0 L${w},0 L${w},${t} ` +
                           `L${vw + r},${t} A${r},${r} 0 0 0 ${vw},${t + r} L${vw},${h} Z`
                }
            }
        }
    }

    // Text sits in the vertical arm, at the end away from the rail, right-aligned:
    // an optional small caption above a label (or anything placed in `content`).
    property string caption: ""
    property int labelSize: Theme.fontBody
    property real textOpacity: 1                // fade the caption, label and content
    default property alias content: extra.data

    Column {
        opacity: root.textOpacity
        width: root.columnWidth - Theme.labelPadding * 2
        x: root.flipX ? root.width - root.columnWidth + Theme.labelPadding : Theme.labelPadding
        y: root.flipY ? Theme.labelPadding / 2 : root.height - height - Theme.labelPadding / 2
        spacing: -Theme.px(2)

        Label {
            visible: root.caption !== ""
            width: parent.width
            text: root.caption
            color: root.labelColor
            size: Theme.fontLabel
            horizontalAlignment: Text.AlignRight
        }
        Label {
            visible: root.label !== ""
            width: parent.width
            text: root.label
            color: root.labelColor
            size: root.labelSize
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignRight
        }
        Item {
            id: extra
            width: parent.width
            implicitHeight: childrenRect.height
            height: implicitHeight
            visible: children.length > 0
        }
    }
}
