import QtQuick

// Rectangular LCARS box with a right-aligned label.
// variant: outline | alert | panel | highlight | primary
Rectangle {
    id: root

    property string variant: "outline"
    property string label: ""
    property int labelSize: Theme.fontBody
    property alias labelItem: text

    implicitWidth: Theme.px(150)
    implicitHeight: Theme.rowHeight

    readonly property bool filled: variant === "panel" || variant === "highlight" || variant === "primary"
    readonly property bool inkLabel: variant === "highlight" || variant === "primary"

    color: variant === "panel" ? Theme.slate900
         : variant === "highlight" ? Theme.slate100
         : variant === "primary" ? Theme.slate500
         : "transparent"
    border.width: filled ? 0 : Theme.borderWidth
    border.color: variant === "alert" ? Theme.red : Theme.slate700

    Label {
        id: text
        text: root.label
        size: root.labelSize
        color: root.variant === "alert" ? Theme.red : root.inkLabel ? Theme.black : Theme.slate300
        font.weight: root.inkLabel ? Font.DemiBold : Font.Medium
        horizontalAlignment: Text.AlignRight
        anchors { fill: parent; leftMargin: Theme.labelPadding; rightMargin: Theme.labelPadding }
    }
}
