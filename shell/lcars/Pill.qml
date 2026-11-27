import QtQuick

// Block with optional half-round caps on either end, plus an optional label.
// It is the building block of every rail segment (see Rail.qml) and of the lead
// label on secondary screens.
//
// QML primer: `Rectangle` can round each corner separately (topLeftRadius, ...).
// A radius of half the height turns an end into a perfect half-circle, which is
// what makes a "cap". The radii below are bindings on `leftCap`/`rightCap`/`height`,
// so toggling a cap or resizing the pill updates the shape immediately.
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

    // The label fills the pill. Where there is a cap, the text starts after the round part
    // (capRadius) instead of the normal padding, so it doesn't run into the curve.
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
