import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// The LCARS frame for one screen. Primary screen: top edge + left column +
// bottom edge joined by elbows. Other screens: top + bottom edges with pill caps.
//
// One transparent full-screen layer window draws everything, so the rails never
// move when the mode changes. The space the frame reserves is held by thin
// zone-reserver windows, and its input region follows what is drawn.
//
// Mode transition (Config.frameMode full | rails | hidden = level 0 | 1 | 2):
// the left column (`leftLevel`) and the top/bottom edges (`edgeLevel`) animate
// one after the other; collapse = min(level, 1) morphs the elbows and slides the
// panels behind the rails; away = level - 1 slides the rails off the screen.
// KWin resizes maximized windows from the exclusive zones, so by default they
// follow the animation; with autohide.animateWindows = false they change once
// instead (after the animation when hiding, before it when revealing).
Scope {
    id: frame

    required property ShellScreen modelData
    property bool primary: false
    readonly property string screenInfo: modelData.width + " × " + modelData.height
                                         + (primary ? " · PRIMARY" : " · SECONDARY")

    readonly property int targetLevel: Config.frameMode === "hidden" ? 2 : Config.frameMode === "rails" ? 1 : 0
    // The left column and the top/bottom edges animate one after the other, so
    // windows change size along one axis at a time (see `go`). 0 full, 1 rails, 2 hidden.
    property real leftLevel: targetLevel
    property real edgeLevel: targetLevel
    property int zoneLevel: targetLevel
    readonly property real leftCollapse: Math.min(leftLevel, 1)
    readonly property real leftAway: Math.max(leftLevel - 1, 0)
    readonly property real collapse: Math.min(edgeLevel, 1)
    readonly property real away: Math.max(edgeLevel - 1, 0)

    // The applet slid out in Rails mode (one at a time); null = none.
    property var peeked: null
    function togglePeek(applet: var): void { peeked = peeked === applet ? null : applet }

    // Freeze the initial values so the animations below can drive them.
    Component.onCompleted: {
        leftLevel = leftLevel; edgeLevel = edgeLevel; zoneLevel = zoneLevel
        leftSampled = leftLevel; edgeSampled = edgeLevel
    }

    // Hiding: left column first, then top and bottom together. Revealing: the reverse.
    onTargetLevelChanged: go()
    function go(): void {
        peeked = null
        if (targetLevel < zoneLevel) zoneLevel = targetLevel
        const revealing = targetLevel < Math.max(leftLevel, edgeLevel)
        const step = lvl => Math.max(1, Math.abs(targetLevel - lvl) * Theme.animRetract)
        const leftMs = primary ? step(leftLevel) : 1       // no left column on other screens
        const edgeMs = step(edgeLevel)
        hideSeq.stop()
        revealSeq.stop()
        const seq = revealing ? revealSeq : hideSeq
        for (const m of [seq.first, seq.second]) {
            m.to = targetLevel
            m.duration = m.property === "leftLevel" ? leftMs : edgeMs
        }
        seq.start()
    }
    component Move: NumberAnimation {
        target: frame
        easing.type: Theme.easing
    }
    component Phases: SequentialAnimation {
        property alias first: one
        property alias second: two
        property string firstProperty
        property string secondProperty
        Move { id: one; property: firstProperty }
        Move { id: two; property: secondProperty }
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
    Timer {
        interval: 33
        repeat: true
        running: hideSeq.running || revealSeq.running
        onTriggered: frame.sync()
    }
    function zone(full: int, sampled: real): int {
        const p = Config.animateWindows ? sampled : zoneLevel
        return Math.round(p <= 1 ? full + (Theme.railZone - full) * p : Theme.railZone * (2 - p))
    }

    // Reserves one screen edge and draws nothing.
    component ZoneReserver: PanelWindow {
        required property string side
        required property int reserved

        screen: frame.modelData
        anchors { top: side !== "bottom"; bottom: side !== "top"; left: true; right: side !== "left" }
        implicitWidth: side === "left" ? 1 : 0
        implicitHeight: side === "left" ? 0 : 1
        exclusiveZone: reserved
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-zone-" + side
    }

    ZoneReserver { side: "top"; reserved: frame.zone(Theme.frameEdgeHeight, frame.edgeSampled) }
    ZoneReserver { side: "bottom"; reserved: frame.zone(Theme.frameEdgeHeight, frame.edgeSampled) }
    LazyLoader {
        active: frame.primary
        ZoneReserver { side: "left"; reserved: frame.zone(Theme.columnZone, frame.leftSampled) }
    }

    PanelWindow {
        id: win

        screen: frame.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: Math.min(frame.leftLevel, frame.edgeLevel) < 1.999
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-frame"
        // Esc closes a peeked applet; clicking outside it does too (the whole window takes input then).
        WlrLayershell.keyboardFocus: frame.peeked !== null ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: frame.peeked !== null ? null : hits

        // Where the frame is drawn: the edges shrink to their rails in Rails mode.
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
        Region {
            id: hits
            Region { item: topHit }
            Region { item: bottomHit }
            Region { item: leftHit }
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: frame.peeked = null

            MouseArea {
                anchors.fill: parent
                enabled: frame.peeked !== null
                onClicked: frame.peeked = null
            }

            FrameEdge {
                id: topEdge
                edge: "top"
                width: parent.width
                height: Theme.frameEdgeHeight
                y: -frame.away * Theme.railZone
                elbow: frame.primary
                collapse: frame.collapse
                peeked: frame.peeked
                onAppletClicked: applet => frame.togglePeek(applet)
                elbowExtra: Component {
                    Column {
                        spacing: -Theme.px(2)
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.px(5)
                            Label { id: sdCap; text: "STARDATE"; color: Theme.black; size: Theme.fontLabel }
                            Label {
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
                leadLabel: frame.modelData.name

                // Secondary screens have no elbows: clock + stardate go in the panel.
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
                Rectangle {
                    visible: !frame.primary
                    Layout.preferredWidth: Math.ceil(Theme.borderWidth)
                    Layout.fillHeight: true
                    color: Theme.hairline
                }
                // Secondary screens keep the plain rail, so this label is only an applet on the primary.
                Label {
                    visible: !frame.primary
                    text: frame.screenInfo
                    size: Theme.fontItem
                }
                Applet {
                    visible: frame.primary
                    Label { text: frame.screenInfo; size: Theme.fontItem }
                }
                Applet { visible: frame.primary; MediaControls {} }
                Item { Layout.fillWidth: true }
                Applet {
                    visible: frame.primary
                    SessionButton { cornerRadius: Theme.px(Config.panelButtonRadius, 0) }
                }
            }

            FrameEdge {
                id: bottomEdge
                edge: "bottom"
                width: parent.width
                height: Theme.frameEdgeHeight
                y: parent.height - height + frame.away * Theme.railZone
                elbow: frame.primary
                collapse: frame.collapse
                peeked: frame.peeked
                onAppletClicked: applet => frame.togglePeek(applet)
                elbowLabel: "ACCESS"
                elbowInteractive: true
                elbowColor: elbowPressed ? Theme.slate700
                          : elbowHovered ? Theme.slate100
                          : Overlays.launcherOpen ? Theme.slate300 : Theme.slate500
                onElbowClicked: Overlays.setLauncher(!Overlays.launcherOpen)
                leadLabel: frame.modelData.name

                Applet {
                    visible: tasks.count > 0
                    TaskRow { id: tasks; screen: frame.modelData }
                }
            }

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
