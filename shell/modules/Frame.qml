import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// The LCARS frame for one screen. Primary screen: top edge + left column +
// bottom edge joined by elbows. Other screens: top + bottom edges with pill caps.
Scope {
    id: frame

    required property ShellScreen modelData
    property bool primary: false
    readonly property string screenInfo: modelData.width + " × " + modelData.height
                                         + (primary ? " · PRIMARY" : " · SECONDARY")

    // Top and bottom are declared before the left column so their exclusive
    // zones are applied first and the column fits between them.
    FrameWindow {
        screen: frame.modelData
        edge: "top"
        fullContent: Component {
            FrameEdge {
                edge: "top"
                elbow: frame.primary
                elbowExtra: Component {
                    Column {
                        spacing: -Theme.px(2)
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.px(5)
                            Label { id: sdCap; text: "STARDATE"; color: Theme.black; size: Theme.fontLabel }
                            Label {
                                anchors.baseline: sdCap.baseline
                                text: Time.stardate; color: Theme.black
                                size: Theme.fontItem; font.weight: Font.DemiBold
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.px(3)
                            Label { id: hhmm; text: Time.time; color: Theme.black; size: Theme.fontHeadline; font.weight: Font.DemiBold }
                            Label { anchors.baseline: hhmm.baseline; text: Time.seconds; color: Theme.black; size: Theme.fontBody }
                        }
                    }
                }
                leadLabel: frame.modelData.name

                // Secondary screens have no elbows: clock + stardate go in the panel.
                ColumnLayout {
                    visible: !frame.primary
                    spacing: 0
                    Label { text: Time.date; color: Theme.blue; size: Theme.fontLabel }
                    Row {
                        spacing: Theme.px(4)
                        Label { id: rowTime; text: Time.time; color: Theme.coral; size: Theme.fontHeadline }
                        Label { text: Time.seconds; color: Theme.slate300; size: Theme.fontBody; anchors.baseline: rowTime.baseline }
                    }
                }
                ColumnLayout {
                    visible: !frame.primary
                    spacing: 0
                    Label { text: "STARDATE"; color: Theme.blue; size: Theme.fontLabel }
                    Label { text: Time.stardate; color: Theme.coral; size: Theme.fontValue }
                }
                Rectangle {
                    visible: !frame.primary
                    Layout.preferredWidth: Math.ceil(Theme.borderWidth)
                    Layout.fillHeight: true
                    color: Theme.hairline
                }
                // Secondary screens keep the plain rail, so this label is only an applet on the primary.
                Label {
                    visible: !frame.primary
                    text: frame.screenInfo
                    size: Theme.fontItem
                }
                Applet {
                    visible: frame.primary
                    Label { text: frame.screenInfo; size: Theme.fontItem }
                }
                Applet { visible: frame.primary; MediaControls {} }
                Item { Layout.fillWidth: true }
                Applet {
                    visible: frame.primary
                    SessionButton { cornerRadius: Theme.px(Config.panelButtonRadius, 0) }
                }
            }
        }
        railContent: Component { RailEdge { edge: "top"; elbow: frame.primary } }
    }

    FrameWindow {
        screen: frame.modelData
        edge: "bottom"
        fullContent: Component {
            FrameEdge {
                edge: "bottom"
                elbow: frame.primary
                elbowLabel: "ACCESS"
                elbowInteractive: true
                elbowColor: elbowPressed ? Theme.slate700
                          : elbowHovered ? Theme.slate100
                          : Overlays.launcherOpen ? Theme.slate300 : Theme.slate500
                onElbowClicked: Overlays.setLauncher(!Overlays.launcherOpen)
                leadLabel: frame.modelData.name

                Applet {
                    visible: tasks.count > 0
                    TaskRow { id: tasks; screen: frame.modelData }
                }
            }
        }
        railContent: Component { RailEdge { edge: "bottom"; elbow: frame.primary } }
    }

    LazyLoader {
        active: frame.primary
        FrameWindow {
            screen: frame.modelData
            edge: "left"
            fullSize: Theme.columnZone
            fullContent: Component { LeftColumn {} }
            railContent: Component { LeftRail {} }
        }
    }
}
