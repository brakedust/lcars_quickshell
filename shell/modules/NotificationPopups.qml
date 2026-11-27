import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Stack of notification cards, top-right of the primary screen's application
// area (mockups/ver03/desktop-frame.svg). exclusiveZone 0 makes KWin place the
// surface inside the work area, i.e. below the top frame and left of nothing.
PanelWindow {
    id: root

    readonly property int maxCards: 4
    readonly property var cards: Notifications.list.slice(-maxCards).reverse()   // newest first

    anchors { top: true; right: true }
    margins { top: Theme.px(16); right: Theme.px(16) }
    implicitWidth: Theme.px(420)
    implicitHeight: Math.max(1, stack.implicitHeight)
    exclusiveZone: 0
    color: "transparent"
    visible: cards.length > 0
    mask: Region { item: stack }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-notifications"

    ColumnLayout {
        id: stack
        width: parent.width
        spacing: Theme.gap * 2

        Repeater {
            model: root.cards
            delegate: NotificationCard {
                required property var modelData
                notification: modelData
                Layout.fillWidth: true
            }
        }
    }

    component NotificationCard: Item {
        id: card

        property Notification notification
        readonly property bool critical: notification && notification.urgency === NotificationUrgency.Critical
        readonly property color accent: critical ? Theme.red : Theme.slate500

        implicitHeight: body.implicitHeight + Theme.px(30)

        // Background (only under the text area, not the elbow).
        Rectangle {
            x: Theme.px(12); y: Theme.px(20)
            width: parent.width - x; height: parent.height - y
            color: Theme.black
            opacity: 0.88
        }

        // Elbow: left arm + header rail (mockup notification popup).
        Elbow {
            corner: "topLeft"
            color: card.accent
            columnWidth: Theme.px(12)
            armThickness: Theme.px(20)
            outerRadius: Theme.px(12)
            innerRadius: Theme.px(6)
            width: Theme.px(200)
            height: parent.height
        }
        Label {
            x: Theme.px(16); y: 0
            width: Theme.px(178)
            height: Theme.px(20)
            text: card.notification ? (card.notification.appName || "SYSTEM") : ""
            horizontalAlignment: Text.AlignRight
            color: Theme.black
            size: Theme.fontLabel
            font.weight: Font.DemiBold
        }
        Rectangle { x: Theme.px(206); width: parent.width - x - Theme.px(40); height: Theme.px(20); color: card.critical ? Theme.red : Theme.slate300 }
        Pill {
            x: parent.width - width; width: Theme.px(34); height: Theme.px(20)
            rightCap: true
            color: Theme.slate700
        }

        ColumnLayout {
            id: body
            x: Theme.px(28); y: Theme.px(28)
            width: parent.width - x - Theme.px(14)
            spacing: Theme.px(4)

            Label {
                Layout.fillWidth: true
                text: card.notification ? card.notification.summary : ""
                color: card.critical ? Theme.red : Theme.coral
                size: Theme.fontHeadline
                visible: text !== ""
            }
            Text {
                Layout.fillWidth: true
                text: card.notification ? card.notification.body : ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 5
                elide: Text.ElideRight
                color: Theme.slate300
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                visible: text !== ""
            }
            RowLayout {
                visible: card.notification && card.notification.actions.length > 0
                spacing: Theme.gap
                Repeater {
                    model: card.notification ? card.notification.actions : []
                    delegate: Button {
                        required property NotificationAction modelData
                        label: modelData.text || "OPEN"
                        labelSize: Theme.fontBody
                        implicitHeight: Theme.keypadCellHeight
                        implicitWidth: Theme.px(110)
                        onClicked: modelData.invoke()
                    }
                }
            }
            Label {
                text: card.notification ? Qt.formatDateTime(Notifications.receivedAt(card.notification.id), "HH:mm:ss") + " · CLICK TO DISMISS" : ""
                color: Theme.slate700
                size: Theme.fontMicro
            }
        }

        // Click anywhere (except action buttons, which sit above) to dismiss.
        MouseArea {
            id: hover
            z: -1
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: if (card.notification) Notifications.hold(card.notification.id, containsMouse)
            onClicked: if (card.notification) card.notification.dismiss()
        }
    }
}
