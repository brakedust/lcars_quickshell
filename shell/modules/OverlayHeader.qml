import QtQuick
import qs.lcars
import qs.services

// Header of a full-area overlay (Launcher, Switcher): an elbow whose horizontal arm continues
// as a rail, a centred blue title with a dim subtitle, and an outlined counter box at the
// right. It is the overlay's counterpart of a top frame edge (without the panel or applets),
// drawn in the overlay's own panel; it has no mode animation.
//
// Inputs: `elbowLabel` (text on the elbow; the stardate is its caption), `title`, `subtitle`,
// `counter`, and `columnWidth` (the elbow's vertical-arm width). The Launcher uses the full
// frame column so its header lines up with the frame's elbow; the Switcher passes
// Theme.leftRailWidth, which gives the "thin" elbow: no label or stardate, since a thin arm
// has no room for text.
Item {
    id: root

    property string elbowLabel: ""
    property string title: ""
    property string subtitle: ""
    property string counter: ""
    // Width of the elbow's vertical arm: the full frame column, or a thin
    // strip (Theme.leftRailWidth) when the overlay has no left column.
    property int columnWidth: Theme.columnWidth
    // Anything narrower than 60 base px counts as thin (the arm can't hold text).
    readonly property bool thin: columnWidth < Theme.px(60)

    implicitHeight: Theme.px(150)

    Elbow {
        id: elbow
        corner: "topLeft"
        columnWidth: root.columnWidth
        label: root.thin ? "" : root.elbowLabel
        caption: root.thin ? "" : Time.stardate
        // Same geometry as FrameEdge's elbow: the arm plus Theme.elbowArm of horizontal reach.
        width: root.columnWidth + Theme.elbowArm
        height: root.height
    }
    // Default (standard) segments, starting one gap after the elbow. Rail has no explicit
    // height: it takes its implicit one, Theme.railThickness, at the top of the header.
    Rail {
        x: elbow.width + Theme.gap
        width: root.width - x
    }
    // Title and subtitle, centred between the elbow's arm and the counter box, below the rail.
    Column {
        x: root.columnWidth + Theme.px(24)
        y: Theme.railThickness + Theme.px(28)
        width: root.width - x - counterBox.width - Theme.px(24)
        spacing: Theme.px(2)
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.title
            color: Theme.blue
            size: Theme.font(30)
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.subtitle
            color: Theme.blueDim
            size: Theme.fontBody
        }
    }
    // Counter (e.g. "12 ENTRIES"), pinned to the right and just below the rail. `anchors.right`
    // pins its right edge to the parent's; its width also feeds the title column's width above.
    Box {
        id: counterBox
        anchors.right: parent.right
        y: Theme.railThickness + Theme.px(16)
        implicitWidth: Theme.px(150)
        implicitHeight: Theme.px(30)
        label: root.counter
    }
}
