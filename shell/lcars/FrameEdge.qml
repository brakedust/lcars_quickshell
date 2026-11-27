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
// The edge never changes size: `collapse` (0 full … 1 rails) narrows the elbow's
// vertical arm (it keeps its length, so it still meets the left rail's first
// segment) while its text fades, and slides the panel behind the rail. The rail
// and its segments stay exactly where they are. In Rails mode
// the segments are clickable (`appletClicked`) so a single applet can be
// slid out (`peeked`).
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

    property real collapse: 0                    // 0 = full frame, 1 = rails only
    property var peeked: null                    // the applet slid out in Rails mode

    signal elbowClicked
    signal appletClicked(var applet)

    default property alias content: panel.data

    // With applets the panel starts/ends where their segments do, so the content stays put.
    readonly property int appletBleed: rail.applets.length > 0 ? Theme.appletMargin : 0

    readonly property bool isTop: edge === "top"
    readonly property int panelInset: Theme.px(30)
    // The elbow keeps its width so the rail doesn't move; only the vertical arm narrows.
    readonly property int elbowWidth: Theme.columnWidth + Theme.elbowArm

    function mix(a: real, b: real): real { return a + (b - a) * collapse }

    implicitWidth: 800
    implicitHeight: Theme.frameEdgeHeight

    // Black behind the rail and the gap to the screen content.
    Rectangle {
        y: root.isTop ? 0 : root.height - height
        width: root.width
        height: Theme.railZone
        color: Theme.black
    }

    // The panel slides behind the rail, so it's clipped at the rail's inner edge.
    Item {
        id: panelClip
        y: root.isTop ? Theme.railThickness : 0
        width: root.width
        height: root.height - Theme.railThickness
        clip: true

        // Slides away with the panel, so Rails mode shows the application behind it.
        Rectangle {
            width: parent.width
            height: parent.height
            y: (root.isTop ? -height : height) * root.collapse
            color: Theme.black
        }

        Rectangle {
            visible: root.hairline
            opacity: 1 - root.collapse
            x: root.elbow ? Theme.columnWidth + Theme.px(10) : 0
            y: root.isTop ? parent.height - height : 0
            width: root.width - x
            height: Math.ceil(Theme.borderWidth)
            color: Theme.hairline
        }

        RowLayout {
            id: panel
            x: root.elbow ? Theme.columnWidth + root.panelInset - root.appletBleed : 0
            y: root.isTop ? Theme.railGap : parent.height - Theme.railGap - Theme.rowHeight
            width: root.width - x - Theme.px(10) + root.appletBleed
            height: Theme.rowHeight
            spacing: Theme.gap

            // What an Applet needs to know (see Applet.qml).
            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            function hiddenOffset(a: Item): real {
                return root.isTop ? -(y + a.y + a.height) : panelClip.height - (y + a.y)
            }

            Pill {
                visible: !root.elbow
                leftCap: true
                label: root.leadLabel
                Layout.preferredWidth: Theme.px(120)
                Layout.fillHeight: true
            }
        }
    }

    Rail {
        id: rail
        x: root.elbow ? root.elbowWidth + Theme.gap : 0
        y: root.isTop ? 0 : root.height - height
        width: root.width - x
        appletPanel: root.elbow ? panel : null
        panelOrigin: Qt.point(panelClip.x + panel.x, panelClip.y + panel.y)
        interactive: root.collapse > 0.99
        onAppletClicked: applet => root.appletClicked(applet)
        segments: root.elbow ? root.segments
                             : [{ width: 120, color: Theme.slate500, cap: "left" }].concat(root.segments)
    }

    Elbow {
        id: elbowShape
        visible: root.elbow
        corner: root.isTop ? "topLeft" : "bottomLeft"
        color: root.elbowColor
        label: root.elbowLabel
        caption: root.elbowCaption
        labelSize: root.elbowLabelSize
        textOpacity: Math.max(0, 1 - 2 * root.collapse)
        columnWidth: root.mix(Theme.columnWidth, Theme.railThickness)
        outerRadius: root.mix(Theme.elbowOuterRadius, Theme.railOuterRadius)
        innerRadius: root.mix(Theme.elbowInnerRadius, Theme.railInnerRadius)
        Loader { anchors.right: parent.right; sourceComponent: root.elbowExtra }
        width: root.elbowWidth
        height: root.height
        y: root.isTop ? 0 : root.height - height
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
                return p.x < elbowShape.columnWidth
                    || (root.isTop ? p.y < Theme.railThickness
                                   : p.y > elbowShape.height - Theme.railThickness)
            }
        }
    }
}
