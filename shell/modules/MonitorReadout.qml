import QtQuick
import qs.lcars
import qs.services

// A Readout (lcars/Readout.qml: filled panel with label, value, optional meter, detail line)
// that shows one registered monitor (services/Monitors.qml). Used by LeftColumn (the live
// monitors applet) and MonitorPicker (one card per available monitor).
//
// Input: `monitorId` ("cpu", "mem", "net", …). Everything else is derived from
// Monitors.view(monitorId).
Readout {
    id: root

    // `required` = the user of this component must set it.
    required property string monitorId
    // { label, value, level, alert, detail, lines }. Monitors.view reads SystemStats
    // properties, so this binding re-evaluates (and the readout updates) whenever a figure
    // changes; no timer is needed here.
    readonly property var v: Monitors.view(monitorId)

    // These feed Readout's own properties directly.
    label: v.label
    value: v.value
    level: v.level
    alert: v.alert
    detail: v.detail

    // A child of Readout lands in its `content` area (a `default property alias`), under the
    // title row. Extra text lines (NET's DN/UP rates) go here; most monitors have none.
    Column {
        // A Repeater makes one delegate per entry of the model; for a list of strings,
        // `modelData` is the current string.
        Repeater {
            model: root.v.lines
            Label {
                required property string modelData
                // 14 px line pitch as in the mockup; Antonio's natural line height
                // overflows the panel.
                height: Theme.font(14)
                text: modelData
                color: Theme.blue
                size: Theme.font(13)
            }
        }
    }
}
