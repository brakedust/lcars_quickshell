import QtQuick

// Filled slate panel (desktop-frame.svg left column): label top-left, value
// top-right in coral, an optional segmented meter, and a dim detail line at the
// bottom right. `content` is free space under the title row for custom lines
// (the NET panel puts its DN/UP rates there).
Rectangle {
    id: root

    property string label
    property string value: "—"
    property real level: -1                     // 0..1 shows the meter; < 0 hides it
    property bool alert: false                  // meter turns red
    property string detail: ""
    default property alias content: body.data

    implicitHeight: Theme.readoutHeight
    color: Theme.slate900

    Label {
        x: Theme.labelPadding
        y: Theme.labelPadding
        text: root.label
        size: Theme.fontBody
    }
    Label {
        anchors { right: parent.right; rightMargin: Theme.labelPadding; top: parent.top; topMargin: Theme.labelPadding / 2 }
        text: root.value
        color: Theme.coral
        size: Theme.fontValue
    }

    Item {
        id: body
        x: Theme.labelPadding
        y: Theme.px(32, 18)
        width: parent.width - 2 * Theme.labelPadding
        height: parent.height - y

        Gauge {
            visible: root.level >= 0
            width: parent.width
            level: root.level
            color: root.alert ? Theme.red : Theme.blue
        }
    }

    Label {
        anchors { right: parent.right; rightMargin: Theme.labelPadding; bottom: parent.bottom; bottomMargin: Theme.px(4, 2) }
        text: root.detail
        color: Theme.slate700
        size: Theme.fontLabel
    }
}
