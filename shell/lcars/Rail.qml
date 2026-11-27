import QtQuick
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

    // Applet mode. `panelOrigin` is where the panel's top-left corner is, in
    // this rail's parent's coordinates (the panel may sit inside a clipping item).
    property Item appletPanel: null
    property point panelOrigin: Qt.point(appletPanel ? appletPanel.x : 0, appletPanel ? appletPanel.y : 0)
    // Applet segments become clickable (Rails mode: slide the applet out).
    property bool interactive: false
    signal appletClicked(var applet)
    property color fillerColor: Theme.slate700

    // Visible applets in the panel. Doesn't depend on their positions, so a
    // panel can size itself from `applets.length` without a binding loop.
    readonly property var applets: {
        const out = []
        const kids = appletPanel ? appletPanel.children : []
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (k.isApplet && k.visible && (vertical ? k.height : k.width) > 0) out.push(k)
        }
        return out
    }

    // [{ start, length, color }] along the rail, null without applets.
    readonly property var spans: {
        if (applets.length === 0) return null
        return applets.map(a => vertical
            ? { start: a.y + panelOrigin.y - y, length: a.height, color: a.segmentColor, applet: a }
            : { start: a.x + panelOrigin.x - x, length: a.width, color: a.segmentColor, applet: a })
    }

    readonly property real extent: vertical ? height : width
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
        // Close the rail with a filler, or stretch the last applet segment when there's no room for one.
        if (extent - prevEnd - g >= Theme.px(14)) {
            out.push({ start: prevEnd + g, length: extent - prevEnd - g, color: fillerColor, cap: "right" })
        } else {
            const last = out[out.length - 1]
            out[out.length - 1] = { start: last.start, length: extent - last.start, color: last.color, cap: "right", applet: last.applet }
        }
        return out
    }

    implicitWidth: vertical ? thickness : 400
    implicitHeight: vertical ? 400 : thickness

    Repeater {
        model: root.pieces
        delegate: Pill {
            required property var modelData
            x: root.vertical ? 0 : modelData.start
            y: root.vertical ? modelData.start : 0
            width: root.vertical ? root.width : modelData.length
            height: root.vertical ? modelData.length : root.height
            readonly property bool clickable: root.interactive && modelData.applet !== undefined && modelData.applet.peekable
            color: clickable && area.containsMouse ? Theme.slate100 : modelData.color
            rightCap: !root.vertical && modelData.cap === "right"
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            MouseArea {
                id: area
                anchors.fill: parent
                enabled: parent.clickable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.appletClicked(modelData.applet)
            }
        }
    }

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
                rightCap: modelData.cap === "right" || modelData.cap === "both"
                label: modelData.label ?? ""
                labelSize: Theme.fontMicro
            }
        }
    }
}
