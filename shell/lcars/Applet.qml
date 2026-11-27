import QtQuick
import QtQuick.Layouts

// A panel applet: a self-contained group of controls in an LCARS panel (media
// controls, session button, task row, system monitors, ...). The rail beside
// the panel draws a segment over each visible applet, as long as the applet.
// The applet is its content plus `margin` along the rail's axis on each side,
// so the segment overhangs the content.
//
// Put the content inside; one child can use Layout.fillWidth (or fillHeight
// when `vertical`) to stretch. `vertical` is for panels beside a vertical rail
// (the left panel): applets stack top to bottom and fill the panel's width.
//
// Hiding: the panel (parent) provides `collapse` (0 shown … 1 collapsed into
// the rails), `peeked` (the one applet currently slid out) and
// `hiddenOffset(applet)` (how far to slide to be behind the rail). An applet
// slides along that offset with the collapse, and back out when peeked.
Item {
    id: root

    readonly property bool isApplet: true       // what Rail looks for
    property bool vertical: false
    property bool peekable: true                // clicking its rail segment slides it out in Rails mode
    property int margin: Theme.appletMargin
    property color segmentColor: Theme.slate300
    default property alias content: holder.data

    readonly property var host: parent
    readonly property bool peeked: host !== null && host.peeked === root
    property real peekAmount: peeked ? 1 : 0
    Behavior on peekAmount { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }
    readonly property real shown: Math.max(1 - (host && host.collapse !== undefined ? host.collapse : 0), peekAmount)
    readonly property real hiddenOffset: host && host.hiddenOffset ? host.hiddenOffset(root) : 0

    implicitWidth: vertical ? holder.implicitWidth : holder.implicitWidth + 2 * margin
    implicitHeight: vertical ? holder.implicitHeight + 2 * margin : Theme.rowHeight
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    enabled: shown > 0.05

    transform: Translate {
        x: root.vertical ? root.hiddenOffset * (1 - root.shown) : 0
        y: root.vertical ? 0 : root.hiddenOffset * (1 - root.shown)
    }

    // Opaque while it overlays the application area.
    Rectangle {
        anchors.fill: parent
        z: -1
        color: Theme.black
    }

    GridLayout {
        id: holder
        flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: 0
        columnSpacing: 0
        x: root.vertical ? 0 : root.margin
        y: root.vertical ? root.margin : 0
        width: root.vertical ? root.width : root.width - 2 * root.margin
        height: root.vertical ? root.height - 2 * root.margin : root.height
    }
}
