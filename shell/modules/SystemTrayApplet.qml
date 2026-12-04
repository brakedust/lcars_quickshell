import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import qs.lcars
import qs.services

IconApplet {
    id: root

    readonly property var trayItems: SystemTray.items
    readonly property int itemCount: trayItems.values.length
    readonly property int displayRowCount: Math.max(1, Math.min(itemCount, 6))

    icon: Component {
        SystemTrayGlyph {
            color: root.itemCount > 0 ? Theme.blue : Theme.slate900
        }
    }
    normalColor: Theme.slate500
    activeColor: Theme.slate100
    outlineColor: Theme.blue
    panelWidth: Theme.px(380)
    panelHeight: Theme.rowHeight + Theme.gap
        + displayRowCount * Theme.rowHeight
        + (displayRowCount - 1) * Theme.gap

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.gap * 2
        spacing: Theme.gap

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowHeight

            Label {
                Layout.fillWidth: true
                text: "SYSTEM TRAY"
                color: Theme.blue
                size: Theme.fontItem
            }
            Label {
                text: String(root.itemCount).padStart(2, "0")
                color: Theme.slate500
                size: Theme.fontLabel
            }
        }

        Label {
            visible: root.itemCount === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: "NO REGISTERED ITEMS"
            color: Theme.slate500
            size: Theme.fontBody
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        Flickable {
            id: itemScroll
            visible: root.itemCount > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: itemList.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: itemList
                width: itemScroll.width
                spacing: Theme.gap

                Repeater {
                    model: root.trayItems

                    delegate: Item {
                        id: trayRow
                        required property var modelData

                        width: itemList.width
                        height: Theme.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            color: rowMouse.containsMouse ? Theme.slate900 : "transparent"
                            border.width: Theme.borderWidth
                            border.color: rowMouse.containsMouse ? Theme.slate300 : Theme.slate700
                        }

                        Image {
                            id: trayIcon
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.labelPadding
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(24)
                            height: Theme.px(24)
                            source: trayRow.modelData.icon
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectFit
                            visible: source !== ""
                        }

                        Label {
                            anchors.left: trayIcon.visible ? trayIcon.right : parent.left
                            anchors.leftMargin: Theme.labelPadding
                            anchors.right: menuLabel.left
                            anchors.rightMargin: Theme.labelPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: trayRow.modelData.tooltipTitle || trayRow.modelData.title
                                || trayRow.modelData.id
                            color: Theme.slate100
                            size: Theme.fontBody
                            elide: Text.ElideRight
                        }

                        Label {
                            id: menuLabel
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.labelPadding
                            anchors.verticalCenter: parent.verticalCenter
                            visible: trayRow.modelData.hasMenu
                            text: "MENU"
                            color: Theme.coral
                            size: Theme.fontLabel
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            onClicked: mouse => {
                                const item = trayRow.modelData
                                if (mouse.button === Qt.MiddleButton) {
                                    item.secondaryActivate()
                                    return
                                }
                                if (mouse.button === Qt.RightButton
                                    || (mouse.button === Qt.LeftButton && item.onlyMenu && item.hasMenu)) {
                                    const popup = Window.window
                                    const position = rowMouse.mapToItem(popup.contentItem, mouse.x, mouse.y)
                                    item.display(popup, Math.round(position.x), Math.round(position.y))
                                    return
                                }
                                if (mouse.button === Qt.LeftButton)
                                    item.activate()
                            }
                        }
                    }
                }
            }
        }
    }
}
