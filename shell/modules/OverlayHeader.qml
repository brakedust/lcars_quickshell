import QtQuick
import qs.lcars
import qs.services

// Header of a full-area overlay (launcher, switcher): elbow + bar, a centred
// blue title with subtitle, and a red counter box on the right.
Item {
    id: root

    property string elbowLabel: ""
    property string title: ""
    property string subtitle: ""
    property string counter: ""
    // Width of the elbow's vertical arm: the full frame column, or a thin
    // strip (Theme.stripWidth) when the overlay has no left column.
    property int columnWidth: Theme.columnWidth
    readonly property bool thin: columnWidth < Theme.px(60)

    implicitHeight: Theme.px(150)

    Elbow {
        id: elbow
        corner: "topLeft"
        columnWidth: root.columnWidth
        label: root.thin ? "" : root.elbowLabel
        caption: root.thin ? "" : Time.stardate
        width: root.columnWidth + Theme.elbowArm
        height: root.height
    }
    Bar {
        x: elbow.width + Theme.gap
        width: root.width - x
    }
    Column {
        x: root.columnWidth + Theme.px(24)
        y: Theme.barThickness + Theme.px(28)
        width: root.width - x - counterBox.width - Theme.px(24)
        spacing: Theme.px(2)
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.title
            color: Theme.blue
            size: Theme.font(30)
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.subtitle
            color: Theme.blueDim
            size: Theme.fontBody
        }
    }
    Box {
        id: counterBox
        anchors.right: parent.right
        y: Theme.barThickness + Theme.px(16)
        implicitWidth: Theme.px(150)
        implicitHeight: Theme.px(30)
        variant: "alert"
        label: root.counter
    }
}
