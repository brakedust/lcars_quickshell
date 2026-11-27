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
//
// The frame animates an elbow by changing columnWidth and the radii (FrameEdge.qml): a
// full elbow has a 150 px vertical arm and text in it; the thin Rails-mode elbow has a
// 14 px arm and the text faded out (`textOpacity`).
//
// QML primer: `Shape` draws a vector outline on the GPU. The `path:` value is a
// JavaScript block returning an SVG path string (M = move to, L = line to, A = arc to,
// Z = close); it is a binding, so the corner is redrawn whenever a size or radius
// changes. `transform: Scale { ... }` flips the finished drawing about the item's centre,
// which is how one path serves all four corners.
Item {
    id: root

    property string corner: "topLeft"          // topLeft | topRight | bottomLeft | bottomRight
    property color color: Theme.slate500
    property int columnWidth: Theme.columnWidth        // width of the vertical arm
    property int armThickness: Theme.railThickness     // thickness of the horizontal arm
    property int outerRadius: Theme.elbowOuterRadius   // rounded outside corner
    property int innerRadius: Theme.elbowInnerRadius   // concave inside corner
    property string label: ""
    property color labelColor: Theme.black

    // Preferred size when none is set: the vertical arm plus the reach of the horizontal one.
    implicitWidth: columnWidth + Theme.elbowArm
    implicitHeight: Theme.frameEdgeHeight - 2

    // Which way to mirror the top-left drawing for the other corners.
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
                // Walk the outline clockwise from the bottom-left corner of the vertical arm:
                //   M0,h        start at the bottom-left
                //   L0,R        up the left edge to where the outer rounding starts
                //   A R,R ...   quarter-circle round the outside corner, ending at (R,0)
                //   L w,0       along the top edge to the right end
                //   L w,t       down by the horizontal arm's thickness
                //   L vw+r,t    back left along the arm's underside, stopping short of the corner
                //   A r,r ...   the concave inner corner (drawn the other way round: sweep 0)
                //   L vw,h      down the vertical arm's right edge
                //   Z           close back to the start
                // R and r are clamped so the arcs never exceed the arm sizes (matters when thin).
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
    // Children written inside `Elbow { ... }` go into `extra` (below the label), e.g. the
    // stardate and clock in the top-left elbow. Note: this means child items are NOT
    // positioned relative to the whole elbow, which is why FrameEdge keeps its click
    // area as a sibling of the elbow rather than a child.
    default property alias content: extra.data

    // `Column` stacks its children vertically. Its position depends on the corner:
    // for bottom corners the text hugs the top of the arm, for top corners the bottom.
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
