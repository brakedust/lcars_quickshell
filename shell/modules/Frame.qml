import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// The LCARS frame for one screen: everything drawn around the application area.
// Primary screen: top frame edge + left column + bottom frame edge, joined by elbows.
// Other screens: top + bottom frame edges with pill caps (no elbows, no left column).
// shell.qml creates one Frame per screen with a `Variants` and sets `primary`; Variants
// supplies `modelData` (the screen). Each panel hides on its own (Config.leftHidden / topHidden /
// bottomHidden, toggled by the AUTOHIDE button, the handles, or `qs ipc -c lcars call frame toggleLeft|toggleTop|toggleBottom`).
//
// How it is built (this is the intricate part):
//
// * The root is a `Scope`: a non-visual Quickshell object that only groups the several
//   windows below. It has no size or position of its own.
// * One transparent full-screen layer-shell window (`win`, a Quickshell `PanelWindow`)
//   draws all the frame edges and the left column. Because it never resizes, the rails
//   never move when a panel hides; only the panels slide and the elbows shrink inside it.
// * The screen space the frame reserves is NOT held by that window (it uses
//   `ExclusionMode.Ignore`). Instead KWin is told through 1 px transparent, input-less
//   "zone-reserver" windows whose `exclusiveZone` is the number of pixels to keep free along
//   one screen edge. KWin derives the work area from those zones, so maximized and tiled
//   windows resize by themselves when a zone changes. Decoupling them from the drawing lets
//   the reserved zone change at a different pace than the pixels.
// * Input: `win` covers the whole screen, so its input region (`mask`) is limited to the
//   places where the frame is currently drawn; everywhere else clicks fall through to the
//   applications. While an applet is peeked the mask is dropped (whole window clickable).
//
// Panel hiding. Each panel (left column, top edge, bottom edge) has its own level, 0 shown …
// 1 hidden, animated on its own (`slide`). A hidden panel slides behind its rail, and the rail
// stays in place. The elbows follow the left panel: they shrink to rails while it is hidden.
// Zones and hit areas follow the levels (see `zone`).
//
// Peek: while a panel is hidden, clicking an applet segment on its rail (FrameEdge /
// LeftColumn emit `appletClicked`) calls `togglePeek`, which stores the applet in `peeked`.
// That applet slides out over the application area (no window resize) while the others stay
// hidden. Esc or a click elsewhere closes it; any panel change clears it (`slide`).
Scope {
    id: frame

    // QML in one paragraph: `property T name: expr` declares a typed field; when `expr` is an
    // expression (not a constant) it is a *binding* that is re-evaluated automatically whenever
    // anything it reads changes. `readonly` forbids assignment from outside; `required` means
    // whoever creates the object must supply it (Variants sets modelData to the screen).
    // `id: frame` (above) names this object so nested objects and functions can refer to it.
    required property ShellScreen modelData
    // Shows the bottom frame edge rail and its ACCESS elbow. Its open-applications panel is
    // not shown; that list lives in the left column.
    readonly property bool bottomEdgeShown: true
    // True on the primary screen only (the one with the left column and elbows).
    property bool primary: false
    // Text of the screen-info applet in the top panel.
    readonly property string screenInfo: modelData.width + " × " + modelData.height
                                         + (primary ? " · PRIMARY" : " · SECONDARY")

    // Hidden state of each panel as requested. An active overlay on the primary screen shows
    // the primary's panels (decision D1) without touching the saved choice in Config, so the
    // desktop layout comes back when the overlay closes.
    readonly property bool overlayUp: Chrome.active && primary
    readonly property bool leftHidden: primary && Config.leftHidden && !overlayUp
    readonly property bool topHidden: Config.topHidden && !overlayUp
    readonly property bool bottomHidden: Config.bottomHidden && !overlayUp
    // What is currently drawn, 0 = shown … 1 = hidden behind the rail (fractions mid-animation).
    // Each panel is animated on its own (see `slide`).
    property real leftLevel: 0
    property real topLevel: 0
    property real bottomLevel: 0
    // The space each panel reserves, 0 (shown) … 1 (hidden); see `sync`.
    property real leftSampled: 0
    property real topSampled: 0
    property real bottomSampled: 0

    // The applet slid out while its panel is hidden (one at a time); null = none. `var` = untyped. Each
    // Applet compares itself to this to decide whether to slide out.
    property var peeked: null
    property bool calendarOpen: false
    // A JS function inside a QML object; clicking the peeked applet's segment again closes it.
    function togglePeek(applet: var): void { peeked = peeked === applet ? null : applet }

    // Levels start at their requested state; from then on only the `slide` animations change
    // them, so a hidden panel never jumps when the window is first built.
    Component.onCompleted: {
        leftLevel = leftHidden ? 1 : 0
        topLevel = topHidden ? 1 : 0
        bottomLevel = bottomHidden ? 1 : 0
        sync()
    }

    // Hover reveal (autohide.reveal = "hover"): an applet slides out while the pointer is on its
    // segment, and closes once the pointer has left both the segment and the edge. The delay
    // lets the pointer cross from the rail into the panel without the applet closing.
    function hoverPeek(applet: var, inside: bool): void {
        if (inside) { closeTimer.stop(); peeked = applet }
        else closeTimer.restart()
    }
    Timer {
        id: closeTimer
        interval: 350
        onTriggered: if (!topEdge.pointerOver && !bottomEdge.pointerOver && !leftColumn.pointerOver) frame.peeked = null
    }

    // `onXChanged` is the handler of the signal Qt emits whenever property X changes. Each
    // panel slides on its own as soon as its hidden flag changes.
    onLeftHiddenChanged: slide(leftAnim, leftHidden, leftLevel)
    onTopHiddenChanged: slide(topAnim, topHidden, topLevel)
    onBottomHiddenChanged: slide(bottomAnim, bottomHidden, bottomLevel)
    readonly property real revealScale: 0.7
    // Starts a panel sliding to its target (0 shown, 1 hidden). Duration is proportional to the
    // distance left, so a reversed slide takes only as long as it needs (at least 1 ms). Reveals
    // are scaled down: OutCubic has a slow tail, so a reveal at the hide's length reads as slower.
    // Tune `revealScale` until the two directions feel the same.
    function slide(anim: NumberAnimation, hidden: bool, level: real): void {
        peeked = null
        anim.stop()
        anim.to = hidden ? 1 : 0
        anim.duration = Math.max(1, Math.abs(anim.to - level) * Config.retractMs * (hidden ? 1 : revealScale))
        anim.start()
        sync()
    }
    // A NumberAnimation on one panel's level. `target` and `property` are set by the instance
    // below; `to` and `duration` are set by `slide`.
    component PanelSlide: NumberAnimation {
        target: frame
        easing.type: Theme.easing
        onStopped: frame.sync()
    }
    PanelSlide { id: leftAnim; property: "leftLevel" }
    PanelSlide { id: topAnim; property: "topLevel" }
    PanelSlide { id: bottomAnim; property: "bottomLevel" }

    // The space reserved for the frame: follows the animation (maximized windows resize with
    // it) or switches once, see Config.animateWindows. Sampled at ~30 Hz while animating:
    // clients answer each resize a frame or two late, and half as many (bigger) steps look
    // smoother than one per frame.
    function sampledFor(level: real, hidden: bool): real {
        // Without animateWindows: a reveal restores the full zone at once, a hide shrinks it
        // only when the slide has finished.
        return Config.animateWindows ? level : (hidden && level > 0.999 ? 1 : 0)
    }
    function sync(): void {
        leftSampled = sampledFor(leftLevel, leftHidden)
        topSampled = sampledFor(topLevel, topHidden)
        bottomSampled = sampledFor(bottomLevel, bottomHidden)
    }
    // Sampled every Config.zoneIntervalMs (default 33 ms ≈ 30 Hz); only ticks while a panel slides.
    Timer {
        interval: Config.zoneIntervalMs
        repeat: true
        running: leftAnim.running || topAnim.running || bottomAnim.running
        onTriggered: frame.sync()
    }
    // Pixels to reserve along one edge: `full` when the panel is shown, the rail's zone
    // (railZone: rail + gap) when hidden, linear in between.
    function zone(full: int, sampled: real): int {
        return Math.round(full + (Theme.railZone - full) * sampled)
    }

    // Reserves one screen edge and draws nothing: a 1 px transparent, click-through
    // `PanelWindow` (a Wayland layer-shell surface) whose only job is its `exclusiveZone`.
    component ZoneReserver: PanelWindow {
        // side: top | bottom | left. reserved: px to keep free along that edge.
        required property string side
        required property int reserved

        screen: frame.modelData
        // `anchors { … }` glues the surface to screen edges. Three anchored edges stretch it
        // along the side it covers (left and right for top/bottom, top and bottom for left);
        // the other dimension is then the 1 px implicit size (0 = "take what the anchors give").
        anchors { top: side !== "bottom"; bottom: side !== "top"; left: true; right: side !== "left" }
        implicitWidth: side === "left" ? 1 : 0
        implicitHeight: side === "left" ? 0 : 1
        // Pixels, counted from the anchored edge, that KWin keeps clear of maximized and
        // tiled windows (it computes the work area from these).
        exclusiveZone: reserved
        color: "transparent"
        // An empty `Region` = empty input region, so clicks pass through to what is beneath.
        mask: Region {}
        // Attached properties (`Type.prop`) configure the object for another system, here the
        // wlr-layer-shell protocol: `layer` is the stacking layer (Top = above normal windows,
        // below overlays) and `namespace` a name the compositor can match on.
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-zone-" + side
    }

    ZoneReserver { side: "top"; reserved: frame.zone(Theme.frameEdgeHeight, frame.topSampled) }
    ZoneReserver { side: "bottom"; visible: frame.bottomEdgeShown; reserved: frame.zone(Theme.frameEdgeHeight, frame.bottomSampled) }
    // A `LazyLoader` creates its child only while `active` is true (and destroys it when it
    // turns false): the left zone is needed on the primary screen only.
    LazyLoader {
        active: frame.primary
        ZoneReserver { side: "left"; reserved: frame.zone(Theme.columnZone, frame.leftSampled) }
    }

    // The one window that draws the frame. Anchored to all four edges = full screen.
    PanelWindow {
        id: win

        screen: frame.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        // Ignore: this window reserves no space itself (the zone-reservers do) and is not
        // pushed around by other surfaces' zones, so it really covers the whole screen.
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-frame"
        // Keyboard focus is only requested while an applet is peeked, so that Esc reaches the
        // FocusScope below; OnDemand = granted when the user clicks the window, never forced.
        WlrLayershell.keyboardFocus: frame.peeked !== null ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        // Input region. Normally only the three rectangles below (`hits`), so the transparent
        // rest of the screen is click-through. While peeked it is `null` = the whole window
        // takes input, because the slid-out applet extends beyond the hit rectangles and a click
        // outside it must be caught to close it.
        mask: frame.peeked !== null ? null : hits

        // The hit rectangles follow what is drawn. They are invisible `Item`s used only for
        // their geometry (`Region { item: … }` below turns an item's rectangle into a region).
        // A hidden panel leaves only its rail, so each rectangle shrinks from the panel's full
        // size to the rail zone as its level goes 0 → 1; the panels slide inside the window, so
        // the edges and column themselves do not move (only leftColumn.x and the rail do).
        Item {
            id: topHit
            y: topEdge.y
            width: win.width
            height: Theme.frameEdgeHeight + (Theme.railZone - Theme.frameEdgeHeight) * frame.topLevel
        }
        Item {
            id: bottomHit
            visible: frame.bottomEdgeShown
            width: win.width
            height: frame.bottomEdgeShown ? Theme.frameEdgeHeight + (Theme.railZone - Theme.frameEdgeHeight) * frame.bottomLevel : 0
            y: bottomEdge.y + Theme.frameEdgeHeight - height
        }
        Item {
            id: leftHit
            visible: frame.primary
            x: leftColumn.x
            y: topHit.y + topHit.height
            width: frame.primary ? Theme.columnZone + (Theme.railZone - Theme.columnZone) * frame.leftLevel : 0
            height: (frame.bottomEdgeShown ? bottomHit.y : win.height) - y
        }
        // Children of a Region are combined (union) into one input region.
        Region {
            id: hits
            Region { item: topHit }
            Region { item: bottomHit }
            Region { item: leftHit }
        }

        // A FocusScope is the holder of keyboard focus for its subtree; `focus: true` makes
        // it the active receiver for key events inside this window.
        FocusScope {
            // `anchors.fill: parent` makes the item exactly cover its parent (sizes follow it).
            anchors.fill: parent
            focus: true
            // `Keys.onXxx` is an attached signal handler for key presses.
            Keys.onEscapePressed: frame.peeked = null

            // Declared first, so the edges and column (later siblings) are drawn above it and
            // get clicks first. It only catches clicks elsewhere, and only while peeking.
            MouseArea {
                anchors.fill: parent
                enabled: frame.peeked !== null
                onClicked: frame.peeked = null
            }

            // Top frame edge. Its children (the Applets etc. at the end) are placed in its panel,
            // a RowLayout, because FrameEdge declares them its `default property alias content`.
            FrameEdge {
                id: topEdge
                edge: "top"
                width: parent.width
                height: Theme.frameEdgeHeight
                handleWidth: Config.topHandleWidth
                y: 0
                elbow: frame.primary
                collapse: frame.topLevel
                elbowCollapse: frame.leftLevel
                peeked: frame.peeked
                swap: frame.primary ? Chrome.swap : 0
                handover: frame.primary && Chrome.handover
                swapStyle: Config.overlaySwap
                overlayContent: frame.primary ? Chrome.topPanel : []
                elbowInteractive: frame.primary
                elbowColor: topEdge.elbowPressed ? Theme.slate700
                          : topEdge.elbowHovered ? Theme.slate100
                          : frame.calendarOpen ? Theme.slate300 : Theme.slate500
                onElbowClicked: frame.calendarOpen = !frame.calendarOpen
                // `applet => …` is an arrow function taking the signal's parameter.
                onAppletClicked: applet => frame.togglePeek(applet)
                onAppletHovered: (applet, inside) => frame.hoverPeek(applet, inside)
                // A `Component` is a template that is not instantiated here; the elbow loads it
                // (via a Loader) into its label column. Clock and stardate sit on the elbow.
                elbowExtra: Component {
                    Column {
                        // Negative spacing pulls the two rows closer than their line boxes.
                        spacing: -Theme.px(2)
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.px(5)
                            Label { id: sdCap; text: "STARDATE"; color: Theme.black; size: Theme.fontLabel }
                            Label {
                                // Align text baselines, not tops, since the sizes differ.
                                anchors.baseline: sdCap.baseline
                                text: Time.stardate; color: Theme.black
                                size: Theme.fontItem; font.weight: Font.DemiBold
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.px(3)
                            Label { id: hhmm; text: Time.time; color: Theme.black; size: Theme.fontHeadline; font.weight: Font.DemiBold }
                            Label { anchors.baseline: hhmm.baseline; text: Time.seconds; color: Theme.black; size: Theme.fontBody }
                        }
                    }
                }
                // Output name shown in the leading pill cap (only drawn without an elbow).
                leadLabel: frame.modelData.name

                // Secondary screens have no elbows: clock + stardate go in the panel. `visible`
                // is bound, and a hidden item takes no space in a layout, so on the primary
                // screen these panel items cost nothing.
                ColumnLayout {
                    visible: !frame.primary
                    spacing: 0
                    Label { text: Time.date; color: Theme.blue; size: Theme.fontLabel }
                    Row {
                        spacing: Theme.px(4)
                        Label { id: rowTime; text: Time.time; color: Theme.coral; size: Theme.fontHeadline }
                        Label { text: Time.seconds; color: Theme.slate300; size: Theme.fontBody; anchors.baseline: rowTime.baseline }
                    }
                }
                ColumnLayout {
                    visible: !frame.primary
                    spacing: 0
                    Label { text: "STARDATE"; color: Theme.blue; size: Theme.fontLabel }
                    Label { text: Time.stardate; color: Theme.coral; size: Theme.fontValue }
                }
                // Vertical divider. `Layout.*` are attached properties: instructions the
                // parent layout reads (fixed width here, full row height).
                Rectangle {
                    visible: !frame.primary
                    Layout.preferredWidth: Math.ceil(Theme.borderWidth)
                    Layout.fillHeight: true
                    color: Theme.hairline
                }
                // Secondary screens keep the plain rail, so this label is only an applet
                // on the primary (the Applet below).
                Label {
                    visible: !frame.primary
                    text: frame.screenInfo
                    size: Theme.fontItem
                }
                // Primary-screen applets (see lcars/Applet.qml): the rail draws a segment over
                // each visible one. Their content goes in the applet's `holder`, same alias trick.
                Applet {
                    visible: frame.primary
                    Label { text: frame.screenInfo; size: Theme.fontItem }
                }
                Applet { visible: frame.primary; MediaControls {} }
                // Invisible spacer that takes all the spare width, pushing SESSION to the right;
                // the rail draws a filler segment under it. Icon-only applets follow the spacer.
                Item { Layout.fillWidth: true }
                Applet {
                    id: trayApplet
                    visible: frame.primary && SystemTray.items.values.length > 0
                    SystemTrayApplet {
                        revealed: trayApplet.peeked
                        hideIcon: trayApplet.peeked || trayApplet.peekAmount > 0
                    }
                }
                Applet {
                    id: btApplet
                    visible: frame.primary
                    BluetoothApplet {
                        revealed: btApplet.peeked
                        hideIcon: btApplet.peeked || btApplet.peekAmount > 0
                    }
                }
                Applet {
                    id: notificationsApplet
                    visible: frame.primary
                    NotificationApplet {
                        revealed: notificationsApplet.peeked
                        hideIcon: notificationsApplet.peeked || notificationsApplet.peekAmount > 0
                    }
                }
                Applet {
                    visible: frame.primary
                    SessionButton { cornerRadius: Theme.px(Config.panelButtonRadius, 0) }
                }
            }

            // Bottom frame edge: mirror image of the top one; carries the ACCESS elbow.
            FrameEdge {
                id: bottomEdge
                visible: frame.bottomEdgeShown
                edge: "bottom"
                width: parent.width
                handleWidth: Config.topHandleWidth
                height: Theme.frameEdgeHeight
                y: parent.height - height
                elbow: frame.primary
                collapse: frame.bottomLevel
                elbowCollapse: frame.leftLevel
                peeked: frame.peeked
                swap: frame.primary ? Chrome.swap : 0
                handover: frame.primary && Chrome.handover
                swapStyle: Config.overlaySwap
                overlayContent: []
                onAppletClicked: applet => frame.togglePeek(applet)
                onAppletHovered: (applet, inside) => frame.hoverPeek(applet, inside)
                elbowLabel: "ACCESS"
                // The ACCESS elbow is a button: opens/closes the launcher overlay, and its colour
                // shows the state (pressed > hovered > launcher open > idle).
                elbowInteractive: true
                elbowColor: elbowPressed ? Theme.slate700
                          : elbowHovered ? Theme.slate100
                          : Overlays.launcherOpen ? Theme.slate300 : Theme.slate500
                onElbowClicked: Overlays.setLauncher(!Overlays.launcherOpen)
                leadLabel: frame.modelData.name

                // Hidden (so no rail segment) when there are no windows. `tasks` is the id of
                // the TaskRow below; ids are visible anywhere in the same file. The applet's
                // width follows the number of task buttons, so its segment hugs them.
                Applet {
                    visible: tasks.count > 0
                    TaskRow { id: tasks; screen: frame.modelData }
                }
            }

            // Top hide handle: the top rail's right end, a blue block that is not a rail segment.
            // Clicking it hides or shows the top panel.
            Pill {
                x: topEdge.x + topEdge.width - width
                y: topEdge.y
                width: Config.topHandleWidth
                height: Theme.railThickness
                rightCap: true
                color: Theme.blue
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Config.toggleTop()
                }
            }

            // Bottom hide handle: the mirror image at the bottom rail's right end.
            Pill {
                visible: frame.bottomEdgeShown
                x: bottomEdge.x + bottomEdge.width - width
                y: bottomEdge.y + bottomEdge.height - height
                width: Config.topHandleWidth
                height: Theme.railThickness
                rightCap: true
                color: Theme.blue
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Config.toggleBottom()
                }
            }

            // Left column (primary screen only), between the two edges. It slides behind its rail
            // when hidden (collapse); its position and width never change.
            LeftColumn {
                id: leftColumn
                visible: frame.primary
                screen: frame.modelData
                x: 0
                y: Theme.frameEdgeHeight
                width: Theme.columnZone
                height: parent.height - Theme.frameEdgeHeight - (frame.bottomEdgeShown ? Theme.frameEdgeHeight : 0)
                collapse: frame.leftLevel
                peeked: frame.peeked
                onAppletClicked: applet => frame.togglePeek(applet)
                onAppletHovered: (applet, inside) => frame.hoverPeek(applet, inside)
            }

            PopupWindow {
                id: calendarPopup
                anchor.window: win
                anchor.rect.x: Theme.columnWidth + Theme.px(10)
                anchor.rect.y: Theme.frameEdgeHeight
                anchor.rect.width: 1
                anchor.rect.height: 1
                anchor.edges: Edges.Bottom | Edges.Left
                anchor.gravity: Edges.Bottom | Edges.Right
                implicitWidth: calendarPanel.implicitWidth
                implicitHeight: calendarPanel.implicitHeight
                color: "transparent"
                grabFocus: true
                visible: progress > 0
                onClosed: frame.calendarOpen = false

                property real progress: frame.calendarOpen ? 1 : 0
                Behavior on progress {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    CalendarPanel {
                        id: calendarPanel
                        y: (calendarPopup.progress - 1) * height
                    }
                }
            }
        }
    }
}
