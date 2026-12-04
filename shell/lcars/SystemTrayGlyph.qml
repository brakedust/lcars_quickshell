import QtQuick
import qs.lcars

Item {
    property color color: Theme.slate500

    implicitWidth: Theme.px(24)
    implicitHeight: Theme.px(20)

    Rectangle {
        x: Theme.px(2)
        y: Theme.px(3)
        width: parent.width - Theme.px(4)
        height: parent.height - Theme.px(5)
        radius: Theme.px(2)
        color: "transparent"
        border.width: Theme.borderWidth
        border.color: parent.color
    }

    Rectangle {
        x: Theme.px(6)
        y: Theme.px(8)
        width: Theme.px(4)
        height: Theme.px(4)
        radius: Theme.px(2)
        color: parent.color
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: Theme.px(6)
        y: Theme.px(8)
        width: Theme.px(4)
        height: Theme.px(4)
        radius: Theme.px(2)
        color: parent.color
    }
}
