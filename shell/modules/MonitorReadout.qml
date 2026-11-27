import QtQuick
import qs.lcars
import qs.services

// A Readout showing one registered monitor (services/Monitors.qml).
Readout {
    id: root

    required property string monitorId
    readonly property var v: Monitors.view(monitorId)

    label: v.label
    value: v.value
    level: v.level
    alert: v.alert
    detail: v.detail

    Column {
        Repeater {
            model: root.v.lines
            Label {
                required property string modelData
                // 14 px line pitch as in the mockup; Antonio's natural line height overflows the panel.
                height: Theme.font(14)
                text: modelData
                color: Theme.blue
                size: Theme.font(13)
            }
        }
    }
}
