import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// The LCARS frame for one screen: everything drawn around the application area.
// Primary screen: top frame edge + left column + bottom frame edge, joined by elbows.
// Other screens: top + bottom frame edges with pill caps (no elbows, no left column).
// shell.qml creates one Frame per screen with a `Variants` and sets `primary`; Variants
// supplies `modelData` (the screen). Mode changes come from Config.frameMode (the AUTOHIDE
// button, or `qs ipc -c lcars call frame setMode full|rails|hidden`).
//
// How it is built (this is the intricate part):
//
// * The root is a `Scope`: a non-visual Quickshell object that only groups the several
//   windows below. It has no size or position of its own.
// * One transparent full-screen layer-shell window (`win`, a Quickshell `PanelWindow`)
//   draws all the frame edges and the left column. Because it never resizes, the rails
//   never move when the mode changes; only elbows morph and panels slide inside it.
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
// Mode transition (Config.frameMode full | rails | hidden = level 0 | 1 | 2). It has two
// parts so windows change size along one axis at a time: the left column (`leftLevel`)
// and the top/bottom edges together (`edgeLevel`) animate one after the other, hiding as
// left → edges, revealing as edges → left (`go`). For each part, collapse = min(level, 1)
// (0 full … 1 Rails mode) morphs the elbows and slides the panels behind their rails, and
// away = level - 1 (0 Rails … 1 hidden) slides the rails off the screen edge. Levels are
// continuous, so a transition can be interrupted and reversed at any moment.
//
// Window zones: by default they follow the animation (sampled at ~30 Hz, see `zone`), so
// maximized windows resize smoothly with the frame. With autohide.animateWindows = false
// they change once instead (after the animation when hiding, before it when revealing).
//
// Peek: in Rails mode, clicking an applet segment on a rail (FrameEdge / LeftColumn emit
// `appletClicked`) calls `togglePeek`, which stores the applet in `peeked`. That applet
// slides out over the application area (no window resize) while all others stay hidden.
// Esc or a click anywhere else closes it; any mode change clears it (`go`).
//
// Layout of the QML below: transition state → animation (`go`) → zone reservers → window
// (input mask, then the two FrameEdges and the LeftColumn).
Scope {
    id: frame

    // QML in one paragraph: `property T name: expr` declares a typed field; when `expr` is an
    // expression (not a constant) it is a *binding* that is re-evaluated automatically whenever
    // anything it reads changes. `readonly` forbids assignment from outside; `required` means
    // whoever creates the object must supply it (Variants sets modelData to the screen).
    // `id: frame` (above) names this object so nested objects and functions can refer to it.
    required property ShellScreen modelData
    // True on the primary screen only (the one with the left column and elbows).
    property bool primary: false
    // Text of the screen-info applet in the top panel.
    readonly property string screenInfo: modelData.width + " × " + modelData.height
                                         + (primary ? " · PRIMARY" : " · SECONDARY")

    // The requested mode as a number: full 0, rails 1, hidden 2. An active overlay on the
    // primary screen forces the chrome to its minimum level (decision D1), without touching
    // Config.frameMode, so the desktop mode comes back when the overlay closes.
    readonly property int targetLevel: (Chrome.active && primary) ? Chrome.minLevel
        : Config.frameMode === "hidden" ? 2 : Config.frameMode === "rails" ? 1 : 0
    // What is currently drawn (fractions = mid-transition). Left column and top/bottom edges
    // have separate levels so they can animate one after the other, so windows change size
    // along one axis at a time (see `go`). `zoneLevel` only ever holds whole levels: it is
    // what the zones use when autohide.animateWindows is off.
    property real leftLevel: targetLevel
    property real edgeLevel: targetLevel
    property int zoneLevel: targetLevel
    // Visual drives derived from a level (see the file header). `left*` is the left column's,
    // the others belong to the top and bottom edges.
    readonly property real leftCollapse: Math.min(leftLevel, 1)
    readonly property real leftAway: Math.max(leftLevel - 1, 0)
    readonly property real collapse: Math.min(edgeLevel, 1)
    readonly property real away: Math.max(edgeLevel - 1, 0)

    // The applet slid out in Rails mode (one at a time); null = none. `var` = untyped. Each
    // Applet compares itself to this to decide whether to slide out.
    property var peeked: null
    // A JS function inside a QML object; clicking the peeked applet's segment again closes it.
    function togglePeek(applet: var): void { peeked = peeked === applet ? null : applet }

    // `Component.onCompleted` runs once the object is fully created. Assigning a property
    // to itself replaces its binding (`leftLevel: targetLevel`) with a plain value, so from
    // now on only the animations in `go` change the levels; otherwise they would jump to
    // targetLevel the moment the mode changes.
    Component.onCompleted: {
        leftLevel = leftLevel; edgeLevel = edgeLevel; zoneLevel = zoneLevel
        leftSampled = leftLevel; edgeSampled = edgeLevel
    }

    // `onXChanged` is the handler of the signal Qt emits whenever property X changes.
    // Hiding: left column first, then top and bottom together. Revealing: the reverse.
    onTargetLevelChanged: go()
    readonly property real revealScale: 0.7
    function go(): void {
        peeked = null
        // Revealing with whole-window resizing: restore the zone before the animation starts.
        // (When hiding, the zone only changes at the end, in Phases.onFinished.)
        if (targetLevel < zoneLevel) zoneLevel = targetLevel
        const revealing = targetLevel < Math.max(leftLevel, edgeLevel)
        // Duration proportional to the distance left, so a reversed transition takes only
        // as long as it needs (at least 1 ms, so a part that has nothing to do ends at once).
        // Reveals are scaled down: OutCubic has a slow tail, so a reveal at the hide's length
        // reads as slower. Tune `revealScale` until the two directions feel the same.
        const scale = revealing ? revealScale : 1
        const step = lvl => Math.max(1, Math.abs(targetLevel - lvl) * Config.retractMs * scale)
        const leftMs = primary ? step(leftLevel) : 1       // no left column on other screens
        const edgeMs = step(edgeLevel)
        hideSeq.stop()
        revealSeq.stop()
        // Point the chosen sequence's two steps at the target and start it. Hiding runs the
        // left column first (unless autohide.edgesFirst); revealing runs the reverse.
        const seq = revealing ? revealSeq : hideSeq
        const leftFirst = revealing ? Config.edgesFirst : !Config.edgesFirst
        seq.firstProperty = leftFirst ? "leftLevel" : "edgeLevel"
        seq.secondProperty = leftFirst ? "edgeLevel" : "leftLevel"
        for (const m of [seq.first, seq.second]) {
            m.to = targetLevel
            m.duration = m.property === "leftLevel" ? leftMs : edgeMs
        }
        seq.start()
    }
    // An inline `component` defines a reusable type local to this file. Move animates one
    // numeric property of the frame (`property` and `to` are filled in by `go`); OutCubic =
    // fast start, soft landing.
    component Move: NumberAnimation {
        target: frame
        easing.type: Theme.easing
    }
    // A SequentialAnimation runs its children one after another. The aliases expose the two
    // Moves so `go` can configure them; `property alias` is another name for an existing object.
    component Phases: SequentialAnimation {
        property alias first: one
        property alias second: two
        property string firstProperty
        property string secondProperty
        Move { id: one; property: firstProperty }
        Move { id: two; property: secondProperty }
        // The zones are final once both parts are done: settle them and the sampled values.
        onFinished: { frame.zoneLevel = frame.targetLevel; frame.sync() }
    }
    Phases { id: hideSeq; firstProperty: "leftLevel"; secondProperty: "edgeLevel" }
    Phases { id: revealSeq; firstProperty: "edgeLevel"; secondProperty: "leftLevel" }

    // The space reserved for the frame: follows the animation (maximized windows
    // resize with it) or switches once, see Config.animateWindows. Sampled at
    // ~30 Hz while animating: clients answer each resize a frame or two late, and
    // half as many (bigger) steps look smoother than one per frame.
    property real leftSampled: 0
    property real edgeSampled: 0
    function sync(): void { leftSampled = leftLevel; edgeSampled = edgeLevel }
    // Sampled every Config.zoneIntervalMs (default 33 ms ≈ 30 Hz); only ticks while one of
    // the animations runs.
    Timer {
        interval: Config.zoneIntervalMs
        repeat: true
        running: hideSeq.running || revealSeq.running
        onTriggered: frame.sync()
    }
    // Pixels to reserve along one edge. `full` is the size in Full mode, `sampled` the level
    // (0..2). Level 0 → 1 shrinks linearly from `full` to the rail's zone (railZone: rail +
    // gap); level 1 → 2 shrinks that to 0 (hidden). Without animateWindows the whole-number
    // `zoneLevel` is used, so the zone jumps instead of gliding.
    function zone(full: int, sampled: real): int {
        const p = Config.animateWindows ? sampled : zoneLevel
        return Math.round(p <= 1 ? full + (Theme.railZone - full) * p : Theme.railZone * (2 - p))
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

    ZoneReserver { side: "top"; reserved: frame.zone(Theme.frameEdgeHeight, frame.edgeSampled) }
    ZoneReserver { side: "bottom"; reserved: frame.zone(Theme.frameEdgeHeight, frame.edgeSampled) }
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
        // Unmapped (not drawn at all) once both parts are fully hidden (level 2).
        visible: Math.min(frame.leftLevel, frame.edgeLevel) < 1.999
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
        // The edges shrink to their rails in Rails mode, hence the interpolation by `collapse`;
        // they also ride along with the edge's slide off screen (topEdge.y, leftColumn.x).
        readonly property real edgeHit: Theme.frameEdgeHeight + (Theme.railZone - Theme.frameEdgeHeight) * frame.collapse
        Item { id: topHit; y: topEdge.y; width: win.width; height: win.edgeHit }
        Item { id: bottomHit; y: bottomEdge.y + Theme.frameEdgeHeight - win.edgeHit; width: win.width; height: win.edgeHit }
        Item {
            id: leftHit
            visible: frame.primary
            x: leftColumn.x
            y: topHit.y + topHit.height
            width: frame.primary ? Theme.columnZone + (Theme.railZone - Theme.columnZone) * frame.leftCollapse : 0
            height: bottomHit.y - y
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
                // `away` pushes the whole edge up by the rail's zone (20 px) as the hidden mode
                // is reached, taking the rail off the screen.
                y: -frame.away * Theme.railZone
                elbow: frame.primary
                collapse: frame.collapse
                peeked: frame.peeked
                swap: frame.primary ? Chrome.swap : 0
                handover: frame.primary && Chrome.handover
                swapStyle: Config.overlaySwap
                overlayContent: frame.primary ? Chrome.topPanel : []
                // `applet => …` is an arrow function taking the signal's parameter.
                onAppletClicked: applet => frame.togglePeek(applet)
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
                // the rail draws a filler segment under it.
                Item { Layout.fillWidth: true }
                Applet {
                    visible: frame.primary
                    SessionButton { cornerRadius: Theme.px(Config.panelButtonRadius, 0) }
                }
            }

            // Bottom frame edge: mirror image of the top one; carries the ACCESS elbow and the
            // task buttons.
            FrameEdge {
                id: bottomEdge
                edge: "bottom"
                width: parent.width
                height: Theme.frameEdgeHeight
                y: parent.height - height + frame.away * Theme.railZone
                elbow: frame.primary
                collapse: frame.collapse
                peeked: frame.peeked
                swap: frame.primary ? Chrome.swap : 0
                handover: frame.primary && Chrome.handover
                swapStyle: Config.overlaySwap
                overlayContent: frame.primary ? Chrome.bottomPanel : []
                onAppletClicked: applet => frame.togglePeek(applet)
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

            // Left column (primary screen only), between the two edges. `leftAway` slides it
            // off the left screen edge when hidden; width/height never change.
            LeftColumn {
                id: leftColumn
                visible: frame.primary
                x: -frame.leftAway * Theme.railZone
                y: Theme.frameEdgeHeight
                width: Theme.columnZone
                height: parent.height - 2 * Theme.frameEdgeHeight
                collapse: frame.leftCollapse
                peeked: frame.peeked
                onAppletClicked: applet => frame.togglePeek(applet)
            }
        }
    }
}
