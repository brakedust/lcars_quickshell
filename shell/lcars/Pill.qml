import QtQuick

// Block with optional half-round caps on either end, plus an optional label.
Rectangle {
    id: root

    property bool leftCap: false
    property bool rightCap: false
    property string label: ""
    property color labelColor: Theme.black
    property int labelSize: Theme.fontItem

    implicitHeight: Theme.rowHeight
    implicitWidth: Theme.px(120)
    color: Theme.slate500

    readonly property real capRadius: height / 2
    topLeftRadius: leftCap ? capRadius : 0
    bottomLeftRadius: leftCap ? capRadius : 0
    topRightRadius: rightCap ? capRadius : 0
    bottomRightRadius: rightCap ? capRadius : 0

    Label {
        visible: root.label !== ""
        text: root.label
        color: root.labelColor
        size: root.labelSize
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignRight
        anchors {
            fill: parent
            leftMargin: root.leftCap ? root.capRadius : Theme.labelPadding
            rightMargin: root.rightCap ? root.capRadius : Theme.labelPadding
        }
    }
}
