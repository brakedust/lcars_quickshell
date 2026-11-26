import QtQuick

// Interactive LCARS box. States (components.svg): normal · hover · pressed ·
// active (toggled) · primary · disabled. `alert` gives the red outline variant.
Rectangle {
    id: root

    property string label: ""
    property int labelSize: Theme.fontItem
    property bool active: false
    property bool primary: false
    property bool alert: false
    property bool enabled: true

    signal clicked

    implicitWidth: Theme.px(150)
    implicitHeight: Theme.rowHeight

    readonly property bool hovered: area.containsMouse && enabled
    readonly property bool pressed: area.pressed && enabled

    readonly property string visualState: !enabled ? "disabled"
        : pressed ? "pressed"
        : active ? "active"
        : primary ? "primary"
        : hovered ? "hover"
        : "normal"
    readonly property bool solid: visualState === "pressed" || visualState === "active" || visualState === "primary"

    color: ({
        disabled: "transparent", pressed: Theme.white, active: Theme.slate100,
        primary: Theme.slate500, hover: Theme.slate900, normal: "transparent"
    })[visualState]
    border.width: solid ? 0 : Theme.borderWidth
    border.color: visualState === "disabled" ? Theme.slate900
                : alert ? Theme.red
                : visualState === "hover" ? Theme.slate300
                : Theme.slate700
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Label {
        text: root.label
        size: root.labelSize
        horizontalAlignment: Text.AlignRight
        anchors { fill: parent; leftMargin: Theme.labelPadding; rightMargin: Theme.labelPadding }
        font.weight: root.solid ? Font.DemiBold : Font.Medium
        color: root.visualState === "disabled" ? Theme.slate900
             : root.solid ? Theme.black
             : root.alert ? Theme.red
             : root.visualState === "hover" ? Theme.slate100
             : Theme.slate300
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
