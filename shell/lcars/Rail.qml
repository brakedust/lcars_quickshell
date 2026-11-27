import QtQuick
import QtQuick.Layouts

// A rail: the thin segmented strip along a frame edge. A horizontal run of LCARS
// segments separated by Theme.gap.
// Each segment: { width: <base px> | "fill", color, cap: "none"|"left"|"right"|"both", label }
// Widths are base values and get scaled by Theme.uiScale.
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

    implicitHeight: thickness
    implicitWidth: 400

    RowLayout {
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
