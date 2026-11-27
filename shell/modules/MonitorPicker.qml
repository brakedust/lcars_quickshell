import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Tool window that chooses which system monitors the left column shows (the selection is
// stored through Config.setMonitorIds, via Monitors.toggle). Every available monitor
// (Monitors.offered) is drawn live as a card; click a card to add or remove it, at most
// Monitors.max. Created on demand by a LazyLoader in shell.qml while Overlays.monitorsOpen
// is true; opened from the launcher's LCARS group or `qs ipc -c lcars call monitors toggle`.
// Closing the window (CLOSE button, or the window manager) sets `visible` to false, and
// shell.qml's `onVisibleChanged` then clears Overlays.monitorsOpen, which unloads it.
//
// `FloatingWindow` is a Quickshell ordinary desktop window (an xdg toplevel that the
// compositor decorates and places), unlike the layer-shell surfaces used by the frame.
FloatingWindow {
    id: root

    title: "LCARS monitors"
    implicitWidth: Theme.px(760)
    implicitHeight: Theme.px(660)
    color: Theme.black

    // The service samples only while something shows its figures (reference count).
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    // Set for 2.5 s after a click that was refused because Monitors.max are already shown;
    // turns the header and hint red. A Timer is one-shot unless `repeat: true`.
    property bool limitHit: false
    Timer { id: limitTimer; interval: 2500; onTriggered: root.limitHit = false }

    // `anchors { fill: parent; margins: … }` makes the layout cover the window with a margin.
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

        // A Flow lays children out left to right and wraps to a new line when full, so the
        // cards reflow with the window width. A Repeater inside it parents its delegates to it.
        Flow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.px(18)

            Repeater {
                // One card per monitor available on this machine (not only the selected ones).
                model: Monitors.offered

                // A `delegate` is the template instantiated per model entry; `modelData` is
                // the entry ({ id, label, note }). `required` makes the Repeater provide it.
                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property bool shown: Monitors.isSelected(modelData.id)

                    width: Theme.px(200)
                    height: Theme.readoutHeight + Theme.px(70)

                    // Card outline: blue = shown in the column, lighter on hover, dim otherwise.
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: Theme.borderWidth
                        border.color: card.shown ? Theme.blue : mouse.containsMouse ? Theme.slate300 : Theme.slate700
                    }

                    // The same live Readout the left column uses, dimmed while not shown.
                    MonitorReadout {
                        x: Theme.px(10); y: Theme.px(10)
                        width: parent.width - Theme.px(20)
                        monitorId: card.modelData.id
                        opacity: card.shown ? 1 : 0.6
                    }
                    // SHOWN / HIDDEN status and the monitor's description, stacked under the
                    // readout by hand (y offsets), each 10 px in from the card's sides.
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

                    // Covers the whole card, on top of the others. Monitors.toggle returns false
                    // when adding would exceed Monitors.max: then flash the limit warning.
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
