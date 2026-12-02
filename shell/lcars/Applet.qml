import QtQuick
import QtQuick.Layouts
import qs.services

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
//
// QML primer: `parent` is the item this one is declared inside; for an applet that is
// the panel layout, so `host` below is how it reads the panel's `collapse` and
// `peeked`. A `Behavior on x` animates every change of x instead of jumping.
// `transform: Translate` moves the *drawing* without changing the item's layout
// position (x/y), so the layout and the rail segments stay where they are while the
// applet visually slides away. Inside a Layout, `Layout.fillWidth` asks the layout to
// stretch the item; here it is on by default for vertical applets.
Item {
    id: root

    // Marker property: Rail and FrameEdge find applets among a panel's children by
    // testing `child.isApplet` (other kinds of child simply don't have it).
    readonly property bool isApplet: true
    property bool vertical: false
    property bool peekable: true                // clicking its rail segment slides it out while hidden
    property int margin: Theme.px(Config.appletMargin, 0)  // extra length on each side along the rail's axis
    property color segmentColor: Theme.slate300 // colour of this applet's rail segment
    // Children written inside `Applet { ... }` go into `holder`, the layout further down.
    default property alias content: holder.data

    // The panel this applet sits in (its parent), and whether this applet is the one
    // currently slid out ("peeked").
    readonly property var host: parent
    readonly property bool peeked: host !== null && host.peeked === root
    // 0..1, animated: how far the peek has slid it out.
    property real peekAmount: peeked ? 1 : 0
    Behavior on peekAmount { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }
    // How visible the applet is: fully shown when the panel is not collapsed, otherwise
    // only as much as the peek has brought it out. 1 = in place, 0 = behind the rail.
    readonly property real shown: Math.max(1 - (host && host.collapse !== undefined ? host.collapse : 0), peekAmount)
    // Distance to slide to be hidden, supplied by the panel (it knows where its rail is).
    readonly property real hiddenOffset: host && host.hiddenOffset ? host.hiddenOffset(root) : 0
    // 0..1 while an overlay swaps the panels in the Cascade style (the panel supplies it; 1 otherwise).
    readonly property real swapAmount: host && host.swapAmountFor ? host.swapAmountFor(root) : 1
    readonly property real swapSlide: (1 - swapAmount) * Theme.px(24) * (hiddenOffset < 0 ? -1 : 1)

    // Width is the content plus a margin on each side (horizontal applets); height likewise
    // for vertical ones. Layouts use these as the applet's preferred size.
    implicitWidth: vertical ? holder.implicitWidth : holder.implicitWidth + 2 * margin
    implicitHeight: vertical ? holder.implicitHeight + 2 * margin : Theme.rowHeight
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    // A hidden applet must not receive clicks.
    enabled: shown > 0.05

    // Slide along the panel's axis (y for top/bottom panels, x for the left panel). The second
    // Translate is the Cascade swap's short slide toward the rail.
    transform: [
        Translate {
            x: root.vertical ? root.hiddenOffset * (1 - root.shown) : 0
            y: root.vertical ? 0 : root.hiddenOffset * (1 - root.shown)
        },
        Translate {
            x: root.vertical ? root.swapSlide : 0
            y: root.vertical ? 0 : root.swapSlide
        }
    ]
    opacity: swapAmount

    // Opaque while it overlays the application area; half transparent while it is peeked
    // out while its panel is hidden (peekAmount is 0 when the applet is in place, so it is opaque there).
    Rectangle {
        anchors.fill: parent
        z: -1
        color: Theme.black
        radius: Theme.px(Config.panelButtonRadius, 0)
        opacity: 1 - 0.5 * root.peekAmount
    }

    // Holds the content: a GridLayout used as a single row (horizontal) or column
    // (vertical) so one component handles both orientations. Inset by `margin` along
    // the rail's axis.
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
