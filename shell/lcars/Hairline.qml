import QtQuick
import QtQuick.Shapes

// Thin frame line along the left side of a content region, with optional
// rounded corners turning onto the top and/or bottom edge, and an optional
// small "scroll mark" on the left edge (components.svg → HAIRLINE FRAME).
//
// QML primer: `Shape` draws vector paths on the GPU. A `ShapePath` sets the fill and
// stroke style, and `PathSvg` describes the outline with an SVG path string (M = move
// to, L = line to, A = arc). The `path:` value below is a JavaScript block that builds
// that string from the current size; being a binding, it is re-run whenever the size
// or any property it reads changes. Backtick strings interpolate `${expression}`.
Item {
    id: root

    // The line always runs down the left side. A rounded corner turns it onto the top
    // and/or bottom edge, so the region it frames looks like a rounded panel.
    property bool topCorner: true
    property bool bottomCorner: false
    property int radius: Theme.hairlineRadius
    property color color: Theme.hairline
    property real lineWidth: Theme.borderWidth
    // A short dark block that sits on the line, like a scrollbar thumb in the mockups.
    property bool scrollMark: false
    property real scrollMarkY: Theme.px(40)

    implicitWidth: 200
    implicitHeight: 100

    Shape {
        anchors.fill: parent
        // The curve renderer draws arcs as true curves (smoother than the default).
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: root.lineWidth
            capStyle: ShapePath.FlatCap
            PathSvg {
                // Path: start at the top-right (or the top of the left edge), optionally arc
                // round the top-left corner, run down the left side, then optionally arc round
                // the bottom-left corner and run out to the right edge.
                path: {
                    const w = root.width, h = root.height, r = root.radius
                    const o = root.lineWidth / 2           // keep the stroke inside the item
                    let p = root.topCorner ? `M${w},${o} L${o + r},${o} A${r},${r} 0 0 0 ${o},${o + r}` : `M${o},0`
                    p += ` L${o},${root.bottomCorner ? h - o - r : h}`
                    if (root.bottomCorner) p += ` A${r},${r} 0 0 0 ${o + r},${h - o} L${w},${h - o}`
                    return p
                }
            }
        }
    }

    Rectangle {
        visible: root.scrollMark
        x: -Theme.px(1)
        y: root.scrollMarkY
        width: Theme.px(4, 2)
        height: Theme.px(60)
        color: Theme.slate900
    }
}
