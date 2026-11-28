import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Overlay that chooses which system monitors the left column shows (the selection is stored
// through Config.setMonitorIds, via Monitors.toggle). Every available monitor (Monitors.offered)
// is drawn live as a card; click a card to add or remove it, at most Monitors.max. Like the
// launcher it is a full-area overlay: the rail holds the count and CLOSE, the top panel the
// title and instruction, and the cards fill the content. Opened from the launcher's LCARS group
// or `qs ipc -c lcars call monitors toggle`; Esc or CLOSE clears Overlays.monitorsOpen.
PanelWindow {
    id: root

    // Open/close lifecycle, as in Launcher.qml: `progress` animates the fade, and `mapped`
    // keeps the surface up until the fade-out has finished.
    readonly property bool open: Overlays.monitorsOpen
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }
    property bool mapped: false
    onOpenChanged: {
        if (open) enter()
        else Chrome.release("monitors")   // the panels swap back while the window fades out
    }
    onProgressChanged: {
        if (progress === 0 && !open) mapped = false
    }
    Component.onCompleted: if (open) enter()
    function enter(): void {
        Chrome.request("monitors", { rail: [railPart], topPanel: [titlePart] })
        mapped = true
        Qt.callLater(() => backdrop.forceActiveFocus())
    }
    function close(): void { Overlays.monitorsOpen = false }

    // A newer overlay took the chrome (newest wins, decision D3): close.
    Connections {
        target: Chrome
        function onDisplaced(id: string): void { if (id === "monitors") root.close() }
    }

    // The service samples only while the overlay is on screen (reference count).
    onMappedChanged: SystemStats.users += mapped ? 1 : -1

    // Set for 2.5 s after a click that was refused because Monitors.max are already shown;
    // turns the header and hint red. A Timer is one-shot unless `repeat: true`.
    property bool limitHit: false
    Timer { id: limitTimer; interval: 2500; onTriggered: root.limitHit = false }

    // Chrome parts (Chrome.request), created inside the frame's panels.
    Component {
        id: railPart
        Applet {
            vertical: true
            segmentColor: Theme.slate700
            Layout.fillHeight: true
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.gap
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.slate900
                    Layout.minimumHeight: countLabel.height + Theme.labelPadding * 2
                    Label {
                        id: countLabel
                        anchors { bottom: parent.bottom; left: parent.left; margins: Theme.labelPadding }
                        text: Monitors.count + " / " + Monitors.max + " SHOWN"
                        color: root.limitHit ? Theme.red : Theme.blue
                        size: Theme.fontLabel
                    }
                }
                Button {
                    Layout.fillWidth: true
                    label: "CLOSE"
                    labelSize: Theme.fontBody
                    onClicked: root.close()
                }
            }
        }
    }
    Component {
        id: titlePart
        Applet {
            Layout.fillWidth: true
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.px(24)
                Label { text: "SYSTEM MONITORS"; color: Theme.blue; size: Theme.font(30) }
                Label {
                    text: root.limitHit ? "LIMIT REACHED — REMOVE A MONITOR FIRST" : "CLICK A MONITOR TO SHOW OR HIDE IT"
                    color: root.limitHit ? Theme.red : Theme.blueDim
                    size: Theme.fontBody
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    visible: mapped
    // Full-area layer surface, as the launcher is (see Launcher.qml for why).
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-monitors"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Opaque backdrop that hides the desktop; it holds keyboard focus so Esc reaches it.
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.black
        opacity: root.progress
        focus: true
        Keys.onEscapePressed: root.close()
    }

    // Content: the monitor cards, fading with the overlay.
    ColumnLayout {
        anchors { fill: parent; margins: Theme.px(16) }
        opacity: root.progress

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
