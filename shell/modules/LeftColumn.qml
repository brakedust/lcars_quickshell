import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.lcars
import qs.services

// Left column of the primary screen's frame (mockups/ver03/desktop-frame.svg): the left rail
// (vertical segments, Theme.leftRailWidth wide) beside the left panel (monitors applet,
// AUTOHIDE button, keypad area). Used by Frame.qml, positioned between the top and bottom
// frame edges; it is Theme.columnZone wide in total (the elbows' vertical arm plus a gap).
//
// Inputs: `collapse` (0 shown … 1 hidden behind its rail) and `peeked` (the applet slid out while
// or null), both driven by Frame. Output: signal `appletClicked(applet)`, emitted when a rail
// segment is clicked while hidden (Frame turns it into a peek).
//
// It never changes size: `collapse` slides the panel left behind the rail (the rail stays put)
// and morphs the AUTOHIDE button into its blue rail segment. Each Applet in the panel slides
// itself by `hiddenOffset` (see lcars/Applet.qml); the applet in `peeked` slides back out.
// The rail is in applet mode (`appletPanel`), so its segments are drawn over the applets, and
// the AUTOHIDE button is drawn *outside* the clipped panel because it spans rail and panel.
// Readouts are live (Phase 4); the desktops keypad arrives in Phase 7 (the keypad area here
// is a placeholder).
Item {
    id: root

    // `property` fields are inputs the parent sets (or bindings to them); `signal` declares
    // an event this item can emit, which the parent handles with `onAppletClicked: …`.
    property real collapse: 0
    property var peeked: null
    // The screen this column is on; the open-applications list filters windows by it.
    property ShellScreen screen

    signal appletClicked(var applet)
    // Forwarded from the rail: the pointer entered or left an applet segment.
    signal appletHovered(var applet, bool inside)

    // True while the pointer is anywhere over this column (used by the hover-reveal close timer).
    readonly property alias pointerOver: columnHover.hovered
    HoverHandler { id: columnHover }

    // Linear blend from `a` (shown) to `b` (hidden).
    function mix(a: real, b: real): real { return a + (b - a) * collapse }

    // The monitors poll only while they can be seen. SystemStats counts its users and samples
    // only while the count is > 0, so register/unregister whenever visibility changes. The
    // handlers: `onWantedChanged` fires when `wanted` changes; `Component.onCompleted` /
    // `onDestruction` run when this object is created / destroyed.
    readonly property bool wanted: collapse < 0.999 || peeked !== null
    onWantedChanged: wanted ? SystemStats.users++ : SystemStats.users--
    Component.onCompleted: {
        if (wanted) SystemStats.users++
        rebuild()
    }
    Component.onDestruction: if (wanted) SystemStats.users--

    // Black behind the rail.
    Rectangle { width: Theme.railZone; height: root.height; color: Theme.black }

    // The panel slides left behind the rail, so it's clipped at the rail's right edge:
    // `clip: true` hides everything this item's children draw outside its rectangle.
    Item {
        id: panelClip
        x: Theme.leftRailWidth
        width: Theme.columnZone - Theme.leftRailWidth
        height: root.height
        clip: true

        // Slides away with the panel, so the application behind it shows once it is hidden.
        Rectangle {
            width: parent.width
            height: parent.height
            x: -width * root.collapse
            color: Theme.black
        }

        // Vertical hairline separating the column from the application area.
        Rectangle {
            opacity: 1 - root.collapse
            x: parent.width - width
            width: Math.ceil(Theme.borderWidth)
            height: parent.height
            color: Theme.hairline
        }

        // The panel proper: applets stacked top to bottom, one rail segment beside each. It
        // is the Applets' parent, so they read `collapse`, `peeked` and `hiddenOffset` from
        // it. It stops short of the clip's right edge, leaving a margin before the hairline.
        ColumnLayout {
            id: panel
            visible: Chrome.swap < 1 && !Chrome.handover
            y: Theme.gap
            width: Theme.columnWidth - Theme.leftRailWidth
            height: parent.height - Theme.gap
            spacing: Theme.gap
            opacity: Config.overlaySwap === "colour" ? 1 - Chrome.swap : 1
            transform: Translate {
                x: Config.overlaySwap === "tuck" ? -Chrome.swap * panelClip.width : 0
                y: Config.overlaySwap === "roll" ? -Chrome.swap * panelClip.height : 0
            }

            // What an Applet needs to know (see Applet.qml).
            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            // How far (negative x) an applet must move to be fully behind the rail. The
            // applet applies it scaled by how hidden it is.
            function hiddenOffset(a: Item): real { return -(x + a.x + a.width) }
            function swapAmountFor(a: Item): real { return root.cascadeAmount(a, false) }

            // System monitors (services/Monitors.qml; chosen in the LCARS MONITORS picker).
            // `Layout.*` are attached properties read by the parent layout. The applet has no
            // content while no monitor is selected, so it is hidden (and gets no rail segment).
            Applet {
                vertical: true
                visible: Monitors.count > 0
                segmentColor: Theme.white
                Layout.leftMargin: Theme.gap
                ColumnLayout {
                    spacing: Theme.gap
                    Layout.fillWidth: true
                    // A Repeater instantiates its delegate (the child below) once per model
                    // entry; here the model is a list of monitor ids and `modelData` is the
                    // current entry.
                    Repeater {
                        model: Monitors.selected
                        MonitorReadout {
                            required property string modelData
                            monitorId: modelData
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // Reserves the AUTOHIDE button's place. The button itself is drawn
            // below, outside the clip, because it spans the rail as well. Not peekable (a
            // click on its segment is AUTOHIDE's own); margin 0 and a transparent segment
            // leave a hole in the rail for the button.
            Applet {
                id: autohideSlot
                vertical: true
                peekable: false
                margin: 0
                segmentColor: "transparent"
                Item { Layout.fillWidth: true; implicitHeight: Theme.keypadCellHeight }
            }

            // Open applications on this screen, as a vertical list of names (TaskRow in vertical
            // mode). Hidden, and without a rail segment, when no windows are open.
            Applet {
                id: taskApplet
                vertical: true
                visible: tasks.count > 0
                segmentColor: Theme.blue
                Layout.leftMargin: Theme.gap
                TaskRow { id: tasks; vertical: true; screen: root.screen }
            }

            // Placeholder for the desktop keypad (Phase 7): decorative LCARS number boxes.
            // `fillHeight` makes it take all the space left under the other applets.
            Applet {
                vertical: true
                segmentColor: Theme.slate700
                Layout.leftMargin: Theme.gap
                Layout.fillHeight: true
                Box {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.keypadCellHeight
                    label: "47-185"
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: Theme.gap
                    color: Theme.slate900
                    opacity: 0.45
                    Label {
                        anchors { right: parent.right; bottom: parent.bottom; margins: Theme.labelPadding }
                        text: "26-217"; color: Theme.slate700; size: Theme.fontLabel
                    }
                }
            }
        }

        // The overlay's panel (see Chrome.qml): same geometry as `panel`. Its applets are
        // created by `rebuild` below, so the rail can draw a segment beside each of them.
        ColumnLayout {
            id: overlayPanel
            visible: Chrome.swap > 0 || Chrome.handover
            // Inset from the rail like the desktop applets (their Layout.leftMargin).
            x: Theme.gap
            y: panel.y
            width: panel.width - Theme.gap
            height: panel.height
            spacing: Theme.gap
            opacity: Config.overlaySwap === "colour" ? Chrome.swap : 1
            transform: Translate {
                x: Config.overlaySwap === "tuck" ? -(1 - Chrome.swap) * panelClip.width : 0
                y: Config.overlaySwap === "roll" ? (1 - Chrome.swap) * panelClip.height : 0
            }

            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            function hiddenOffset(a: Item): real { return -(x + a.x + a.width) }
            function swapAmountFor(a: Item): real { return root.cascadeAmount(a, true) }
        }
    }

    readonly property var overlayContent: Chrome.rail
    property var overlayApplets: []
    // The overlay's panel is the rail's applet source once it is more than half swapped in.
    readonly property var activePanel: Chrome.swap >= 0.5 || Chrome.handover ? overlayPanel : panel

    // Cascade style: each applet fades and slides in or out in turn (see Chrome.stagger).
    function cascadeAmount(a: Item, incoming: bool): real {
        if (Config.overlaySwap !== "cascade") return 1
        const index = Math.max(0, a.parent.children.filter(c => c.isApplet).indexOf(a))
        const p = Chrome.stagger(Chrome.swap, index)
        return incoming ? p : 1 - p
    }

    onOverlayContentChanged: rebuild()

    // Replaces the overlay's applets: each Component in `overlayContent` is instantiated as
    // a child of `overlayPanel` (see FrameEdge.rebuild for the same pattern).
    function rebuild(): void {
        for (const a of overlayApplets) a.destroy()
        overlayApplets = []
        for (const c of overlayContent) overlayApplets.push(c.createObject(overlayPanel))
    }

    // The left rail. In applet mode (`appletPanel`) it collects the panel's visible Applets
    // and draws one segment beside each (white beside the monitors, slate beside the keypad
    // area; none beside AUTOHIDE, which has a transparent segment) and a filler segment in
    // the gaps. It meets the elbows' vertical arms and never moves.
    Rail {
        id: leftRail
        vertical: true
        appletPanel: root.activePanel
        // The panel sits inside the clip item, so the rail needs the panel's origin in this
        // item's coordinates to line its segments up with the applets.
        panelOrigin: Qt.point(panelClip.x + root.activePanel.x, panelClip.y + root.activePanel.y)
        // Segments only react to clicks once fully hidden (0.99 = "close enough").
        interactive: root.collapse > 0.99
        flash: Config.overlaySwap === "colour" ? Math.sin(Math.PI * Chrome.swap) : 0
        onAppletClicked: applet => root.appletClicked(applet)
        onAppletHovered: (applet, inside) => root.appletHovered(applet, inside)
        y: panelClip.y + panel.y
        width: Theme.leftRailWidth
        height: panel.height
    }

    // Shown: a button spanning rail and panel. Hidden: the blue rail segment (the same
    // button, narrowed to the rail's width, its caption faded out in the first half of the
    // transition). Placed at its placeholder's (autohideSlot) position, in root coordinates.
    Button {
        visible: Chrome.swap < 1 && !Chrome.handover
        opacity: 1 - Chrome.swap
        x: 0
        y: autohideSlot.y + panel.y + panelClip.y
        width: root.mix(Theme.columnWidth, Theme.leftRailWidth)
        implicitHeight: Theme.keypadCellHeight
        label: "AUTOHIDE"
        labelSize: Theme.fontBody
        labelOpacity: Math.max(0, 1 - 2 * root.collapse)
        primary: true
        primaryColor: Theme.blue
        activeColor: Theme.blue
        cornerRadius: Theme.px(Config.panelButtonRadius, 0)
        onClicked: Config.toggleLeft()
    }
}
