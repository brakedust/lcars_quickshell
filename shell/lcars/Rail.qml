import QtQuick

// Thin frame edge used in Rails mode (mockups/ver03/autohide-rails.svg):
// a small elbow plus the single segmented bar, or pill caps without the elbow.
Item {
    id: root

    property string edge: "top"           // top | bottom
    property bool elbow: true

    implicitHeight: Theme.railZone
    implicitWidth: 400

    Elbow {
        id: corner
        visible: root.elbow
        corner: root.edge === "top" ? "topLeft" : "bottomLeft"
        columnWidth: Theme.railThickness
        armThickness: Theme.railThickness
        outerRadius: Theme.railOuterRadius
        innerRadius: Theme.railInnerRadius
        width: Theme.railThickness + Theme.px(106)
        height: root.height
    }

    Bar {
        x: root.elbow ? corner.width + Theme.gap : 0
        y: root.edge === "top" ? 0 : root.height - height
        width: root.width - x
        thickness: Theme.railThickness
        segments: root.elbow ? standard
                             : [{ width: 120, color: Theme.slate500, cap: "left" }].concat(standard)
    }
}
