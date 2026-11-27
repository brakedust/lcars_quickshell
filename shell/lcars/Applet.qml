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
Item {
    id: root

    readonly property bool isApplet: true       // what Rail looks for
    property bool vertical: false
    property int margin: Theme.appletMargin
    property color segmentColor: Theme.slate300
    default property alias content: holder.data

    implicitWidth: vertical ? holder.implicitWidth : holder.implicitWidth + 2 * margin
    implicitHeight: vertical ? holder.implicitHeight + 2 * margin : Theme.rowHeight
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical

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
