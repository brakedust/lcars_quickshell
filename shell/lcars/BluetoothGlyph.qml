import QtQuick
import QtQuick.Shapes

// The Bluetooth rune drawn as one stroked polyline, so it scales and recolours
// with the theme instead of relying on an icon theme.
Shape {
    id: root

    property color color: Theme.blue
    property real size: Theme.px(24)

    width: size
    height: size
    // The curve renderer gives smoother joins at small sizes (as in Hairline.qml).
    preferredRendererType: Shape.CurveRenderer

    // The path is authored on a 24 unit grid and scaled to `size`, so it stays a static string.
    transform: Scale {
        xScale: root.size / 24
        yScale: root.size / 24
    }

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: 3
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathSvg {
            path: "M6 6 L18 18 L12 24 L12 0 L18 6 L6 18"
        }
    }
}
