import QtQuick
import QtQuick.Layouts

// One edge of the LCARS frame (mockups/ver03): an elbow whose horizontal arm
// continues as the edge's rail, an LCARS panel next to it that holds the
// content, and a hairline separating it from the application area.
// Top and bottom edges are mirror images.
//
// Children are placed in the panel (a RowLayout); use
// `Item { Layout.fillWidth: true }` to push items to the right.
//
// Without an elbow (secondary screens) the rail and panel start with pill caps.
Item {
    id: root

    property string edge: "top"                  // top | bottom
    property bool elbow: true
    property string elbowLabel: ""
    property string elbowCaption: ""
    property int elbowLabelSize: Theme.fontBody
    property Component elbowExtra: null           // custom content under the caption
    property color elbowColor: Theme.slate500
    property string leadLabel: ""                // pill-cap label when elbow is false
    property var segments: rail.standard
    property bool hairline: true
    property bool elbowInteractive: false         // emits elbowClicked, hover cursor
    readonly property bool elbowHovered: elbowArea.containsMouse
    readonly property bool elbowPressed: elbowArea.pressed

    signal elbowClicked

    default property alias content: panel.data

    // With applets the panel starts/ends where their segments do, so the content stays put.
    readonly property int appletBleed: rail.applets.length > 0 ? Theme.appletMargin : 0

    readonly property bool isTop: edge === "top"
    readonly property int panelInset: Theme.px(30)

    implicitWidth: 800
    implicitHeight: Theme.frameEdgeHeight

    Elbow {
        id: elbowShape
        visible: root.elbow
        corner: root.isTop ? "topLeft" : "bottomLeft"
        color: root.elbowColor
        label: root.elbowLabel
        caption: root.elbowCaption
        labelSize: root.elbowLabelSize
        Loader { anchors.right: parent.right; sourceComponent: root.elbowExtra }
        height: root.height
        width: implicitWidth
    }

    // A sibling of the Elbow, not a child: Elbow's default property reparents
    // children into its label column, which would collapse this area to ~zero size.
    MouseArea {
        id: elbowArea
        x: elbowShape.x
        y: elbowShape.y
        width: elbowShape.width
        height: elbowShape.height
        visible: root.elbow
        enabled: root.elbowInteractive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.elbowClicked()

        // Only the L (vertical arm + rail-side arm), not the empty inner corner.
        containmentMask: QtObject {
            function contains(p: point): bool {
                return p.x < Theme.columnWidth
                    || (root.isTop ? p.y < Theme.railThickness
                                   : p.y > elbowShape.height - Theme.railThickness)
            }
        }
    }

    Rail {
        id: rail
        x: root.elbow ? elbowShape.width + Theme.gap : 0
        y: root.isTop ? 0 : root.height - height
        width: root.width - x
        appletPanel: root.elbow ? panel : null
        segments: root.elbow ? root.segments
                             : [{ width: 120, color: Theme.slate500, cap: "left" }].concat(root.segments)
    }

    RowLayout {
        id: panel
        x: root.elbow ? Theme.columnWidth + root.panelInset - root.appletBleed : 0
        y: root.isTop ? Theme.railThickness + Theme.railGap
                      : root.height - Theme.railThickness - Theme.railGap - Theme.rowHeight
        width: root.width - x - Theme.px(10) + root.appletBleed
        height: Theme.rowHeight
        spacing: Theme.gap

        Pill {
            visible: !root.elbow
            leftCap: true
            label: root.leadLabel
            Layout.preferredWidth: Theme.px(120)
            Layout.fillHeight: true
        }
    }

    Rectangle {
        visible: root.hairline
        x: root.elbow ? Theme.columnWidth + Theme.px(10) : 0
        y: root.isTop ? root.height - height : 0
        width: root.width - x
        height: Math.ceil(Theme.borderWidth)
        color: Theme.hairline
    }
}
