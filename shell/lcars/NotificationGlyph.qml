import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property color color: Theme.slate100
    property real size: Theme.px(24)

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer
    transform: Scale {
        xScale: root.size / 24
        yScale: root.size / 24
    }

    ShapePath {
        fillColor: root.color
        strokeColor: root.color
        strokeWidth: 1
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathSvg {
            path: "M12 2 A2 2 0 0 0 10 4 C6.7 4.8 5 7.5 5 11 V16 L3 18 V19 H21 V18 L19 16 V11 C19 7.5 17.3 4.8 14 4 A2 2 0 0 0 12 2 Z M9 21 C9.6 23 14.4 23 15 21 Z"
        }
    }
}
