import QtQuick
import QtQuick.Layouts
import qs.services

// One edge of the LCARS frame (mockups/ver03): an elbow whose horizontal arm
// continues as the edge's rail, an LCARS panel next to it that holds the
// content, and a hairline separating it from the application area.
// Top and bottom edges are mirror images.
//
// Children are placed in the panel (a RowLayout); use
// `Item { Layout.fillWidth: true }` to push items to the right.
//
// The edge never changes size. `collapse` (0 shown … 1 hidden) slides this edge's panel
// behind its rail, and makes the rail's segments clickable (`appletClicked`) so a single
// applet can be slid out (`peeked`). `elbowCollapse` (0 … 1) narrows the elbow's vertical arm
// (it keeps its length, so it still meets the left rail's first segment) and fades its text;
// Frame drives it from the left column, so the elbows shrink when the left panel hides.
// The rail and its segments stay exactly where they are.
//
// Without an elbow (secondary screens) the rail and panel start with pill caps.
//
// Structure, back to front: a black strip behind the rail; the panel (a clipped area
// holding its own black background, the hairline and the RowLayout with the content);
// the rail; the elbow; and the elbow's click area. The panel is *clipped* at the rail's
// inner edge, so when it slides toward the rail it appears to go behind it.
//
// QML primer: `property Component elbowExtra` takes a *component definition* (a piece
// of QML not yet instantiated); the Elbow's `Loader` creates it on demand. `default
// property alias content: panel.data` forwards children written inside `FrameEdge { }`
// to the panel. `signal` declares an event; `onAppletClicked` etc. are its handlers.
// `readonly property` values are bindings that other code can read but not set.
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
    property int handleWidth: 0                  // hide handle at the rail's right end; the rail and applets stop a gap short of it
    readonly property real handleReserve: handleWidth > 0 ? handleWidth + Theme.gap : 0
    property bool elbowInteractive: false         // emits elbowClicked, hover cursor
    readonly property bool elbowHovered: elbowArea.containsMouse
    readonly property bool elbowPressed: elbowArea.pressed

    // Set by Frame.qml: how far this edge's panel is hidden (0 = shown, 1 = behind its rail),
    // how far the elbow has shrunk (driven by the left panel), and which applet (if any) is
    // currently slid out.
    property real collapse: 0                    // 0 = panel shown, 1 = panel hidden (rail only)
    property real elbowCollapse: 0               // 0 = elbow full, 1 = elbow shrunk to its rail
    property var peeked: null                    // the applet slid out while the panel is hidden

    // An active overlay takes over the panel (see Chrome.qml): `swap` runs 0 (desktop) to 1
    // (overlay) and `swapStyle` picks how the two panels trade places. The desktop applets
    // and the overlay's Components (`overlayContent`, one Applet each) are both kept, and the
    // one that is more than half swapped in is the rail's applet source.
    property real swap: 0
    property string swapStyle: "tuck"            // tuck | roll | cascade | colour
    property bool handover: false                // one overlay is handing the chrome to another
    property var overlayContent: []
    property var overlayApplets: []
    readonly property bool overlayOnTop: swap >= 0.5 || handover
    readonly property var activePanel: overlayOnTop ? overlayPanel : panel
    // +1 for the bottom edge, -1 for the top edge: the direction a tucked panel moves in.
    readonly property int tuckDir: isTop ? -1 : 1

    // Per-applet amount (0..1) for the Cascade style; 1 (no change) for the other styles.
    // `incoming` is true for the overlay's panel, false for the desktop's.
    function cascadeAmount(a: Item, incoming: bool): real {
        if (swapStyle !== "cascade") return 1
        const index = Math.max(0, a.parent.children.filter(c => c.isApplet).indexOf(a))
        const p = Chrome.stagger(swap, index)
        return incoming ? p : 1 - p
    }

    signal elbowClicked
    signal appletClicked(var applet)
    // Forwarded from the rail: the pointer entered or left an applet segment.
    signal appletHovered(var applet, bool inside)

    // True while the pointer is anywhere over this edge (used by the hover-reveal close timer).
    readonly property alias pointerOver: edgeHover.hovered
    HoverHandler { id: edgeHover }
    default property alias content: panel.data

    // With applets the panel starts/ends where their segments do, so the content stays put.
    readonly property int appletBleed: rail.applets.length > 0 ? Theme.px(Config.appletMargin, 0) : 0

    readonly property bool isTop: edge === "top"
    readonly property int panelInset: Theme.px(30)      // gap between the left column and the panel content
    // False hides the applet panel (its background, hairline and applets); the rail stays.
    property bool panelShown: true
    // The elbow keeps its width so the rail doesn't move; only the vertical arm narrows.
    readonly property int elbowWidth: Theme.columnWidth + Theme.elbowArm

    // Linear blend between a (elbow full) and b (elbow shrunk); used for the elbow morph.
    function mix(a: real, b: real): real { return a + (b - a) * elbowCollapse }

    implicitWidth: 800
    implicitHeight: Theme.frameEdgeHeight

    // Black behind the rail and the gap to the screen content.
    Rectangle {
        y: root.isTop ? 0 : root.height - height
        width: root.width
        height: Theme.railZone
        color: Theme.black
    }

    // The panel slides behind the rail, so it's clipped at the rail's inner edge. For an
    // elbow edge the clip also starts at the elbow's vertical arm, so a sliding panel never
    // draws under the elbow. (`clip: true` hides everything drawn outside this Item's
    // rectangle, and also stops pointer events from reaching hidden parts.)
    Item {
        id: panelClip
        visible: root.panelShown
        x: root.elbow ? Theme.columnWidth : 0
        y: root.isTop ? Theme.railThickness : 0
        width: root.width - x
        height: root.height - Theme.railThickness
        clip: true

        // Slides away with the panel, so the application behind it shows once it is hidden.
        Rectangle {
            width: parent.width
            height: parent.height
            y: (root.isTop ? -height : height) * root.collapse
            color: Theme.black
        }

        // The thin line separating the panel from the application area; fades out as the
        // panel collapses. For the top edge it sits on the panel's lower side, for the
        // bottom edge on its upper side.
        Rectangle {
            visible: root.hairline
            opacity: 1 - root.collapse
            x: root.elbow ? Theme.px(10) : 0
            y: root.isTop ? parent.height - height : 0
            width: parent.width - x
            height: Math.ceil(Theme.borderWidth)
            color: Theme.hairline
        }

        // The applets live here: a row laid out left to right with Theme.gap between them.
        // Its x/width are shifted by appletBleed so the *content* keeps its place even
        // though each applet is wider than its content (by appletMargin on each side).
        RowLayout {
            id: panel
            visible: root.swap < 1 && !root.handover
            x: root.elbow ? root.panelInset - root.appletBleed : 0
            y: root.isTop ? Theme.railGap : parent.height - Theme.railGap - Theme.rowHeight
            width: panelClip.width - x - Theme.px(10) + root.appletBleed - root.handleReserve
            height: Theme.rowHeight
            spacing: Theme.gap
            opacity: root.swapStyle === "colour" ? 1 - root.swap : 1
            transform: Translate {
                x: root.swapStyle === "roll" ? -root.swap * panelClip.width : 0
                y: root.swapStyle === "tuck" ? root.tuckDir * root.swap * panelClip.height : 0
            }

            // What an Applet needs to know (see Applet.qml): its parent is this RowLayout,
            // so it reads these properties through `parent`.
            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            // How far (in px, along y) an applet must move to be fully behind the rail:
            // up for the top edge, down for the bottom edge.
            function hiddenOffset(a: Item): real {
                return root.isTop ? -(y + a.y + a.height) : panelClip.height - (y + a.y)
            }
            function swapAmountFor(a: Item): real { return root.cascadeAmount(a, false) }

            // Secondary screens have no elbow: a leading pill with the output name instead.
            Pill {
                visible: !root.elbow
                leftCap: true
                label: root.leadLabel
                Layout.preferredWidth: Theme.px(120)
                Layout.fillHeight: true
            }
        }

        // The overlay's panel: same geometry as `panel`, so the rail and the applets line up
        // whichever one is active. Its applets are created by `rebuild` below.
        RowLayout {
            id: overlayPanel
            visible: root.swap > 0
            x: panel.x
            y: panel.y
            width: panel.width
            height: panel.height
            spacing: Theme.gap
            opacity: root.swapStyle === "colour" ? root.swap : 1
            transform: Translate {
                x: root.swapStyle === "roll" ? (1 - root.swap) * panelClip.width : 0
                y: root.swapStyle === "tuck" ? root.tuckDir * (1 - root.swap) * panelClip.height : 0
            }

            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            function hiddenOffset(a: Item): real {
                return root.isTop ? -(y + a.y + a.height) : panelClip.height - (y + a.y)
            }
            function swapAmountFor(a: Item): real { return root.cascadeAmount(a, true) }
        }
    }

    onOverlayContentChanged: rebuild()
    Component.onCompleted: rebuild()

    // Replaces the overlay's applets: the old ones are destroyed and each Component in
    // `overlayContent` is instantiated as a child of `overlayPanel`.
    function rebuild(): void {
        for (const a of overlayApplets) a.destroy()
        overlayApplets = []
        for (const c of overlayContent) overlayApplets.push(c.createObject(overlayPanel))
    }

    // The rail follows the panel's applets (applet mode) when there is an elbow; secondary
    // screens use the standard decorative segments, starting with a left cap over the lead pill.
    // It starts where the elbow ends (plus a gap), so it never moves when the elbow narrows.
    Rail {
        id: rail
        x: root.elbow ? root.elbowWidth + Theme.gap : 0
        y: root.isTop ? 0 : root.height - height
        width: root.width - x - root.handleReserve
        appletPanel: root.elbow ? root.activePanel : null
        squareEnd: root.handleWidth > 0
        // The panel sits inside panelClip, which is offset from the rail's parent.
        panelOrigin: Qt.point(panelClip.x + root.activePanel.x, panelClip.y + root.activePanel.y)
        // Only while the panel is hidden do clicks on a segment slide its applet out.
        interactive: root.collapse > 0.99
        flash: root.swapStyle === "colour" ? Math.sin(Math.PI * root.swap) : 0
        onAppletClicked: applet => root.appletClicked(applet)
        onAppletHovered: (applet, inside) => root.appletHovered(applet, inside)
        segments: root.elbow ? root.segments
                             : [{ width: 120, color: Theme.slate500, cap: "left" }].concat(root.segments)
    }

    // The corner piece. Its vertical arm narrows (columnWidth) and its radii shrink as the
    // edge collapses, and its text fades out in the first half of the collapse. Its width and
    // height stay constant, which is what keeps the rail and the left rail where they are.
    Elbow {
        id: elbowShape
        visible: root.elbow
        corner: root.isTop ? "topLeft" : "bottomLeft"
        color: root.elbowColor
        label: root.elbowLabel
        caption: root.elbowCaption
        labelSize: root.elbowLabelSize
        textOpacity: Math.max(0, 1 - 2 * root.elbowCollapse)
        columnWidth: root.mix(Theme.columnWidth, Theme.railThickness)
        outerRadius: root.mix(Theme.elbowOuterRadius, Theme.railOuterRadius)
        innerRadius: root.mix(Theme.elbowInnerRadius, Theme.railInnerRadius)
        // `elbowExtra` (e.g. the stardate and clock) is instantiated inside the elbow's
        // text column.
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
        // `containmentMask` lets a custom object decide whether a point is "inside" the
        // MouseArea, so hover and clicks ignore the empty area inside the L.
        containmentMask: QtObject {
            function contains(p: point): bool {
                return p.x < elbowShape.columnWidth
                    || (root.isTop ? p.y < Theme.railThickness
                                   : p.y > elbowShape.height - Theme.railThickness)
            }
        }
    }
}
