import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Left column of the primary screen's frame (mockups/ver03/desktop-frame.svg):
// the left rail (vertical segments, Theme.leftRailWidth wide) beside the left
// panel (monitors, keypad area). It never changes size: `collapse` (0 full …
// 1 rails) slides the panel left behind the rail and morphs the AUTOHIDE button
// into its blue rail segment. In Rails mode the segments are clickable (`appletClicked`).
// Readouts are live (Phase 4); the desktops keypad arrives in Phase 7.
Item {
    id: root

    property real collapse: 0
    property var peeked: null

    signal appletClicked(var applet)

    function mix(a: real, b: real): real { return a + (b - a) * collapse }

    // The monitors poll only while they can be seen.
    readonly property bool wanted: collapse < 0.999 || peeked !== null
    onWantedChanged: wanted ? SystemStats.users++ : SystemStats.users--
    Component.onCompleted: if (wanted) SystemStats.users++
    Component.onDestruction: if (wanted) SystemStats.users--

    // Black behind the rail.
    Rectangle { width: Theme.railZone; height: root.height; color: Theme.black }

    // The panel slides left behind the rail, so it's clipped at the rail's right edge.
    Item {
        id: panelClip
        x: Theme.leftRailWidth
        width: Theme.columnZone - Theme.leftRailWidth
        height: root.height
        clip: true

        // Slides away with the panel, so Rails mode shows the application behind it.
        Rectangle {
            width: parent.width
            height: parent.height
            x: -width * root.collapse
            color: Theme.black
        }

        // Vertical hairline separating the column from the application area.
        Rectangle {
            opacity: 1 - root.collapse
            x: parent.width - width
            width: Math.ceil(Theme.borderWidth)
            height: parent.height
            color: Theme.hairline
        }

        ColumnLayout {
            id: panel
            y: Theme.gap
            width: Theme.columnWidth - Theme.leftRailWidth
            height: parent.height - 2 * Theme.gap
            spacing: Theme.gap

            // What an Applet needs to know (see Applet.qml).
            readonly property real collapse: root.collapse
            readonly property var peeked: root.peeked
            function hiddenOffset(a: Item): real { return -(x + a.x + a.width) }

            // System monitors (services/Monitors.qml; chosen in the LCARS MONITORS picker).
            Applet {
                vertical: true
                visible: Monitors.count > 0
                segmentColor: Theme.white
                Layout.leftMargin: Theme.gap
                ColumnLayout {
                    spacing: Theme.gap
                    Layout.fillWidth: true
                    Repeater {
                        model: Monitors.selected
                        MonitorReadout {
                            required property string modelData
                            monitorId: modelData
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // Reserves the AUTOHIDE button's place. The button itself is drawn
            // below, outside the clip, because it spans the rail as well.
            Applet {
                id: autohideSlot
                vertical: true
                peekable: false
                margin: 0
                segmentColor: "transparent"
                Item { Layout.fillWidth: true; implicitHeight: Theme.keypadCellHeight }
            }

            Applet {
                vertical: true
                segmentColor: Theme.slate700
                Layout.leftMargin: Theme.gap
                Layout.fillHeight: true
                Box {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.keypadCellHeight
                    label: "47-185"
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: Theme.gap
                    color: Theme.slate900
                    opacity: 0.45
                    Label {
                        anchors { right: parent.right; bottom: parent.bottom; margins: Theme.labelPadding }
                        text: "26-217"; color: Theme.slate700; size: Theme.fontLabel
                    }
                }
            }
        }
    }

    // One rail segment beside each applet (white beside the monitors, slate beside
    // the keypad area). It meets the elbows' vertical arms and never moves.
    Rail {
        id: leftRail
        vertical: true
        appletPanel: panel
        panelOrigin: Qt.point(panelClip.x + panel.x, panelClip.y + panel.y)
        interactive: root.collapse > 0.99
        onAppletClicked: applet => root.appletClicked(applet)
        x: 0
        y: panelClip.y + panel.y
        width: Theme.leftRailWidth
        height: panel.height
    }

    // Full: a button spanning rail and panel. Rails: the blue rail segment.
    Button {
        x: 0
        y: autohideSlot.y + panel.y + panelClip.y
        width: root.mix(Theme.columnWidth, Theme.leftRailWidth)
        implicitHeight: Theme.keypadCellHeight
        label: "AUTOHIDE"
        labelSize: Theme.fontBody
        labelOpacity: Math.max(0, 1 - 2 * root.collapse)
        primary: true
        primaryColor: Theme.blue
        activeColor: Theme.blue
        cornerRadius: Theme.px(Config.panelButtonRadius, 0)
        onClicked: Config.toggleAutohide()
    }
}
