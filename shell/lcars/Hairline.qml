import QtQuick
import QtQuick.Shapes

// Thin frame line along the left side of a content region, with optional
// rounded corners turning onto the top and/or bottom edge, and an optional
// small "scroll mark" on the left edge (components.svg → HAIRLINE FRAME).
Item {
    id: root

    property bool topCorner: true
    property bool bottomCorner: false
    property int radius: Theme.hairlineRadius
    property color color: Theme.hairline
    property real lineWidth: Theme.borderWidth
    property bool scrollMark: false
    property real scrollMarkY: Theme.px(40)

    implicitWidth: 200
    implicitHeight: 100

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: root.lineWidth
            capStyle: ShapePath.FlatCap
            PathSvg {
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
