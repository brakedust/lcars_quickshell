import QtQuick

// Interactive LCARS box. States (components.svg): normal · hover · pressed ·
// active (toggled) · primary · disabled.
Rectangle {
    id: root

    property string label: ""
    property int labelSize: Theme.fontItem
    property bool active: false
    property bool primary: false
    property bool enabled: true
    // Colors for the solid states (active / primary); defaults keep existing buttons unchanged.
    property color activeColor: Theme.slate100
    property color primaryColor: Theme.slate500
    // Resting fill, outline and label (defaults keep existing buttons unchanged).
    property color normalColor: "transparent"
    property color outlineColor: Theme.slate700
    property color normalTextColor: Theme.slate300
    property real cornerRadius: 0
    property real labelOpacity: 1

    signal clicked

    implicitWidth: Theme.px(150)
    implicitHeight: Theme.rowHeight
    radius: root.cornerRadius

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
        disabled: "transparent", pressed: Theme.white, active: root.activeColor,
        primary: root.primaryColor, hover: Theme.slate900, normal: root.normalColor
    })[visualState]
    border.width: solid ? 0 : Theme.borderWidth
    border.color: visualState === "disabled" ? Theme.slate900
                : visualState === "hover" ? Theme.slate300
                : root.outlineColor
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Label {
        opacity: root.labelOpacity
        text: root.label
        size: root.labelSize
        horizontalAlignment: Text.AlignRight
        anchors { fill: parent; leftMargin: Theme.labelPadding; rightMargin: Theme.labelPadding }
        font.weight: root.solid ? Font.DemiBold : Font.Medium
        color: root.visualState === "disabled" ? Theme.slate900
             : root.solid ? Theme.black
             : root.visualState === "hover" ? Theme.slate100
             : root.normalTextColor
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
