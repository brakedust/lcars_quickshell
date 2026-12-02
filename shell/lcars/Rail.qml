import QtQuick
import qs.services
import QtQuick.Layouts

// A rail: the thin segmented strip along a frame edge. Two modes:
//
// * Standard: a run of LCARS segments separated by Theme.gap, from `segments`.
//   Each segment: { width: <base px> | "fill", color, cap: "none"|"left"|"right"|"both", label }
//   Widths are base values and get scaled by Theme.uiScale.
// * Applet mode: set `appletPanel` to the panel beside the rail. The rail then
//   draws one segment over each visible Applet in it, and a filler segment in
//   the gaps between them. Segments follow the applets live.
//
// `vertical` runs the rail down the left edge (applet mode only; no caps).
//
// How applet mode works, step by step (each step is a binding that QML re-evaluates
// when its inputs change, so the rail tracks the panel without any update code):
//   applets  -> the panel's visible children that are Applets
//   spans    -> where each one is, in this rail's coordinates
//   pieces   -> spans plus filler segments in the gaps, clipped to the rail
//   Repeater -> draws one Pill per piece
//
// QML primer: `Repeater { model: <JS array> }` creates one delegate per array entry;
// the entry is available inside the delegate as `modelData`. `property var` holds any
// JavaScript value (arrays, objects). `readonly property var x: { ... }` is a binding
// written as a JavaScript block that returns the value.
Item {
    id: root

    // The standard rail from the mockups: bright · dark · long fill · dark cap.
    readonly property var standard: [
        { width: 102, color: Theme.slate100 },
        { width: 134, color: Theme.slate700 },
        { width: "fill", color: Theme.slate300 },
        { width: 34, color: Theme.slate700, cap: "right" }
    ]
    property var segments: standard
    property int thickness: Theme.railThickness
    property bool vertical: false
    // True when the rail ends at a hide handle instead of the screen edge: the last segment
    // gets a square right end, so it sits flush against the handle.
    property bool squareEnd: false

    // Applet mode. `panelOrigin` is where the panel's top-left corner is, in
    // this rail's parent's coordinates (the panel may sit inside a clipping item).
    // The default assumes the panel is a sibling of the rail; owners override it when it isn't.
    property Item appletPanel: null
    property point panelOrigin: Qt.point(appletPanel ? appletPanel.x : 0, appletPanel ? appletPanel.y : 0)
    // Applet segments become clickable (panel hidden: slide the applet out).
    property bool interactive: false
    // 0..1: how much the applet segments are tinted coral (the Colour swap style flashes them).
    property real flash: 0
    // Emitted with the Applet item whose segment was clicked.
    signal appletClicked(var applet)
    // Pointer entered or left an applet segment (used by hover reveal).
    signal appletHovered(var applet, bool inside)
    property color fillerColor: Theme.slate700

    // Visible applets in the panel. Doesn't depend on their positions, so a
    // panel can size itself from `applets.length` without a binding loop.
    // (`isApplet` is a marker property declared by Applet.qml; other children lack it.)
    readonly property var applets: {
        // Reading childrenRect re-runs this when applets are created in the panel: a
        // child list has no change signal of its own.
        const _ = appletPanel ? appletPanel.childrenRect : null
        const out = []
        const kids = appletPanel ? appletPanel.children : []
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (k.isApplet && k.visible && (vertical ? k.height : k.width) > 0) out.push(k)
        }
        return out
    }

    // [{ start, length, color, applet }] along the rail, null without applets.
    // Convert each applet's position from panel coordinates to this rail's: add where the
    // panel is (panelOrigin) and subtract where the rail is (x or y). Along the rail's
    // axis only: x for a horizontal rail, y for a vertical one.
    readonly property var spans: {
        if (applets.length === 0) return null
        return applets.map(a => vertical
            ? { start: a.y + panelOrigin.y - y, length: a.height, color: a.segmentColor, applet: a }
            : { start: a.x + panelOrigin.x - x, length: a.width, color: a.segmentColor, applet: a })
    }

    // Length of the rail along its axis.
    readonly property real extent: vertical ? height : width
    // What actually gets drawn. Walk the spans in order, keeping `prevEnd` (where the last
    // segment finished); Theme.gap separates neighbours, as in the standard rail:
    //   * clip each span to [0, extent] and skip it if less than 1 px remains;
    //   * if the space between the previous segment and this one is at least 8 px, fill it
    //     with a filler segment (smaller gaps are left empty);
    //   * at the end, close the rail with a right-capped filler if >= 14 px remain,
    //     otherwise stretch the last applet segment to the end so no sliver is left.
    readonly property var pieces: {
        if (spans === null) return []
        const g = Theme.gap
        const out = []
        let prevEnd = -g
        for (const s of spans) {
            const start = Math.max(0, s.start)
            const end = Math.min(extent, s.start + s.length)
            if (end - start < 1) continue
            if (start - g - (prevEnd + g) >= Theme.px(8))
                out.push({ start: prevEnd + g, length: start - g - (prevEnd + g), color: fillerColor, cap: "none" })
            out.push({ start: start, length: end - start, color: s.color, cap: "none", applet: s.applet })
            prevEnd = end
        }
        if (out.length === 0) return out
        // Close the rail with a filler, or stretch the last applet segment when there's no
        // room for one.
        const endCap = squareEnd ? "none" : "right"
        if (extent - prevEnd - g >= Theme.px(14)) {
            out.push({ start: prevEnd + g, length: extent - prevEnd - g, color: fillerColor, cap: endCap })
        } else {
            const last = out[out.length - 1]
            out[out.length - 1] = { start: last.start, length: extent - last.start, color: last.color, cap: endCap, applet: last.applet }
        }
        return out
    }

    implicitWidth: vertical ? thickness : 400
    implicitHeight: vertical ? 400 : thickness

    // Applet mode drawing: one Pill per piece, placed absolutely along the rail's axis.
    // The MouseArea inside each Pill is only enabled for applet segments on a hidden panel;
    // `modelData.applet !== undefined` is false for filler segments.
    Repeater {
        model: root.pieces
        delegate: Pill {
            required property var modelData
            x: root.vertical ? 0 : modelData.start
            y: root.vertical ? modelData.start : 0
            width: root.vertical ? root.width : modelData.length
            height: root.vertical ? modelData.length : root.height
            readonly property bool peekTarget: root.interactive && modelData.applet !== undefined && modelData.applet.peekable && Config.appletPeek
            readonly property bool clickable: peekTarget && !Config.hoverReveal
            readonly property color baseColor: peekTarget && area.containsMouse ? Theme.slate100 : modelData.color
            color: Qt.tint(baseColor, Qt.rgba(Theme.coral.r, Theme.coral.g, Theme.coral.b, root.flash * 0.8))
            rightCap: !root.vertical && modelData.cap === "right" && !root.squareEnd
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            MouseArea {
                id: area
                anchors.fill: parent
                enabled: parent.peekTarget
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: if (Config.hoverReveal) root.appletHovered(modelData.applet, true)
                onExited: if (Config.hoverReveal) root.appletHovered(modelData.applet, false)
                onClicked: if (parent.clickable) root.appletClicked(modelData.applet)
            }
        }
    }

    // Standard mode drawing: a RowLayout spreads the segments across the width. A "fill"
    // segment gets `Layout.fillWidth` and takes whatever space the fixed-width ones leave;
    // the others get `Layout.preferredWidth`. Hidden in applet mode and on vertical rails.
    RowLayout {
        visible: root.spans === null && !root.vertical
        anchors.fill: parent
        spacing: Theme.gap

        Repeater {
            model: root.segments
            delegate: Pill {
                required property var modelData
                Layout.fillWidth: modelData.width === "fill"
                Layout.preferredWidth: modelData.width === "fill" ? -1 : Theme.px(modelData.width)
                Layout.fillHeight: true
                color: modelData.color ?? Theme.slate300
                leftCap: modelData.cap === "left" || modelData.cap === "both"
                rightCap: (modelData.cap === "right" || modelData.cap === "both") && !root.squareEnd
                label: modelData.label ?? ""
                labelSize: Theme.fontMicro
            }
        }
    }
}
