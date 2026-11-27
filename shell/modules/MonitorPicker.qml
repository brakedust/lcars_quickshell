import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Chooses which system monitors the left column shows. Every available monitor
// is drawn live; click one to add or remove it (at most Monitors.max). Opened
// from the launcher's LCARS group or `qs ipc -c lcars call monitors toggle`.
FloatingWindow {
    id: root

    title: "LCARS monitors"
    implicitWidth: Theme.px(760)
    implicitHeight: Theme.px(660)
    color: Theme.black

    // The service samples only while something shows its figures.
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    property bool limitHit: false
    Timer { id: limitTimer; interval: 2500; onTriggered: root.limitHit = false }

    ColumnLayout {
        anchors { fill: parent; margins: Theme.px(24) }
        spacing: Theme.px(16)

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(14)
            Label { text: "SYSTEM MONITORS"; color: Theme.blue; size: Theme.fontValue }
            Label {
                text: Monitors.count + " / " + Monitors.max + " SHOWN IN THE LEFT COLUMN"
                color: root.limitHit ? Theme.red : Theme.slate700
                size: Theme.fontLabel
                Layout.fillWidth: true
            }
            Button {
                label: "CLOSE"
                onClicked: root.visible = false
            }
        }

        Label {
            text: root.limitHit ? "LIMIT REACHED — REMOVE A MONITOR FIRST" : "CLICK A MONITOR TO SHOW OR HIDE IT"
            color: root.limitHit ? Theme.red : Theme.slate300
            size: Theme.fontBody
        }

        Flow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.px(18)

            Repeater {
                model: Monitors.offered

                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property bool shown: Monitors.isSelected(modelData.id)

                    width: Theme.px(200)
                    height: Theme.readoutHeight + Theme.px(70)

                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: Theme.borderWidth
                        border.color: card.shown ? Theme.blue : mouse.containsMouse ? Theme.slate300 : Theme.slate700
                    }

                    MonitorReadout {
                        x: Theme.px(10); y: Theme.px(10)
                        width: parent.width - Theme.px(20)
                        monitorId: card.modelData.id
                        opacity: card.shown ? 1 : 0.6
                    }
                    Label {
                        x: Theme.px(10)
                        y: Theme.readoutHeight + Theme.px(18)
                        width: parent.width - Theme.px(20)
                        text: card.shown ? "SHOWN" : "HIDDEN"
                        color: card.shown ? Theme.blue : Theme.slate700
                        size: Theme.fontBody
                    }
                    Label {
                        x: Theme.px(10)
                        y: Theme.readoutHeight + Theme.px(18) + Theme.fontBody + Theme.px(2)
                        width: parent.width - Theme.px(20)
                        text: card.modelData.note
                        color: Theme.slate700
                        size: Theme.fontLabel
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Monitors.toggle(card.modelData.id)) return
                            root.limitHit = true
                            limitTimer.restart()
                        }
                    }
                }
            }
        }
    }
}
