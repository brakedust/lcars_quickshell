import QtQuick

// Rectangular LCARS box with a right-aligned label (components.svg).
//
// QML primer: a .qml file defines one reusable component, named after the file
// (this one is `Box`). Its root object (`Rectangle`) is the component itself, so
// users write `Box { label: "CPU"; variant: "panel" }` and may also set any
// Rectangle property. `id: root` names an object so code in this file can refer
// to it. A value like `Theme.rowHeight` is a *binding*: QML re-evaluates it
// whenever something it reads changes, so the box restyles itself automatically.
//
// variant: outline (border only) | panel (dark fill, readouts)
//        | highlight (bright fill, dark text) | primary (mid-slate fill, dark text)
Rectangle {
    id: root

    property string variant: "outline"
    property string label: ""
    property int labelSize: Theme.fontBody
    // Gives callers access to the inner Label (font, alignment, ...).
    property alias labelItem: text

    // The size the box *wants*. Layouts use it unless the user sets a width/height.
    implicitWidth: Theme.px(150)
    implicitHeight: Theme.rowHeight

    // Derived flags. `readonly` bindings can be read from outside but not assigned.
    readonly property bool filled: variant === "panel" || variant === "highlight" || variant === "primary"
    readonly property bool inkLabel: variant === "highlight" || variant === "primary"

    // `a ? x : b ? y : z` picks the fill by variant; outline boxes stay hollow.
    color: variant === "panel" ? Theme.slate900
         : variant === "highlight" ? Theme.slate100
         : variant === "primary" ? Theme.slate500
         : "transparent"
    border.width: filled ? 0 : Theme.borderWidth
    border.color: Theme.slate700

    // `anchors { fill: parent; ... }` stretches the label over the whole box, inset by
    // the margins; right alignment then pushes the text against the right edge.
    Label {
        id: text
        text: root.label
        size: root.labelSize
        color: root.inkLabel ? Theme.black : Theme.slate300
        font.weight: root.inkLabel ? Font.DemiBold : Font.Medium
        horizontalAlignment: Text.AlignRight
        anchors { fill: parent; leftMargin: Theme.labelPadding; rightMargin: Theme.labelPadding }
    }
}
