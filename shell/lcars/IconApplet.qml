import QtQuick
import Quickshell
import qs.lcars

// An icon applet (DesignConventions.md 2.1): one icon in a panel segment. Hovering
// or clicking it opens a popup panel anchored below it, and the icon is hidden while
// the panel is open. The panel content is the default child; `icon` is a Component.
//
// QML primer: `default property alias` routes every child declared in this item
// into `panelHost`, so a user of this type writes the panel contents directly inside it.
Item {
    id: root

    property Component icon
    property color normalColor: Theme.slate500
    property color activeColor: Theme.slate100
    property color outlineColor: Theme.slate700
    property real panelWidth: Theme.px(360)
    // Height of the panel content; the popup adds a gap around it.
    property real panelHeight: 0
    property bool grabFocus: false
    property bool opened: false
    // Set by the wrapping Applet while the rail has slid it out (a hidden panel), so the
    // panel shows in place of the icon.
    property bool revealed: false
    // Keep the glyph hidden throughout the peek animation, including its return behind the rail.
    property bool hideIcon: false
    readonly property bool hovered: trigger.hovered
    property bool panelHovered: false
    default property alias panelContent: panelHost.data

    // Emitted whenever the panel closes, so the user can reset its own state.
    signal panelClosed()

    implicitWidth: Theme.rowHeight
    implicitHeight: Theme.rowHeight

    function openPanel(): void {
        closeTimer.stop()
        opened = true
    }

    function closePanel(): void {
        closeTimer.stop()
        if (!opened)
            return
        opened = false
        panelClosed()
    }

    onRevealedChanged: revealed ? openPanel() : scheduleClose()

    function scheduleClose(): void {
        if (!trigger.hovered && !panelHovered && !revealed)
            closeTimer.restart()
    }

    Button {
        id: trigger
        anchors.fill: parent
        active: root.opened || hovered
        activeColor: root.activeColor
        normalColor: root.normalColor
        outlineColor: root.outlineColor
        onHoveredChanged: hovered ? root.openPanel() : root.scheduleClose()
        onClicked: root.opened ? root.closePanel() : root.openPanel()
    }

    Loader {
        anchors.centerIn: parent
        sourceComponent: root.icon
        visible: !root.opened && !root.revealed && !root.hideIcon
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: {
            if (!trigger.hovered && !root.panelHovered && !root.revealed)
                root.closePanel()
        }
    }

    PopupWindow {
        id: panelWindow
        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.margins.top: Theme.gap
        grabFocus: root.grabFocus
        implicitWidth: root.panelWidth
        implicitHeight: root.panelHeight + Theme.gap * 4
        color: "transparent"
        visible: root.opened
        onClosed: root.closePanel()

        Item {
            id: surface
            width: panelWindow.width
            height: panelWindow.height

            HoverHandler {
                onHoveredChanged: {
                    root.panelHovered = hovered
                    if (hovered)
                        closeTimer.stop()
                    else
                        root.scheduleClose()
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.black
                opacity: 0.96
                border.width: Theme.borderWidth
                border.color: Theme.blue
                radius: Theme.hairlineRadius
            }

            Hairline {
                anchors.fill: parent
                topCorner: true
                bottomCorner: true
                color: Theme.blue
            }

            Item {
                id: panelHost
                anchors.fill: parent
            }
        }
    }
}
