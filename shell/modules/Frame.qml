import Quickshell
import Quickshell.Io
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
    signal toggleGallery

    Process { id: konsole; command: ["konsole"] }

    // Top and bottom are declared before the left column so their exclusive
    // zones are applied first and the column fits between them.
    FrameWindow {
        screen: frame.modelData
        edge: "top"
        fullContent: Component {
            FrameEdge {
                edge: "top"
                elbow: frame.primary
                elbowLabel: "03-9168"
                leadLabel: frame.modelData.name

                ColumnLayout {
                    spacing: 0
                    Label { text: "SCREEN"; color: Theme.blue; size: Theme.fontLabel }
                    Label { text: frame.modelData.name; color: Theme.coral; size: Theme.fontValue }
                }
                Label {
                    text: frame.modelData.width + " × " + frame.modelData.height
                          + (frame.primary ? " · PRIMARY" : " · SECONDARY")
                    size: Theme.fontItem
                }
                Item { Layout.fillWidth: true }
                Button {
                    visible: frame.primary
                    label: "GALLERY"
                    onClicked: frame.toggleGallery()
                }
            }
        }
        railContent: Component { Rail { edge: "top"; elbow: frame.primary } }
    }

    FrameWindow {
        screen: frame.modelData
        edge: "bottom"
        fullContent: Component {
            FrameEdge {
                edge: "bottom"
                elbow: frame.primary
                elbowLabel: "ACCESS"
                leadLabel: frame.modelData.name

                Button { visible: frame.primary; label: "KONSOLE"; onClicked: konsole.startDetached() }
                Item { Layout.fillWidth: true }
                SessionButton { visible: frame.primary }
            }
        }
        railContent: Component { Rail { edge: "bottom"; elbow: frame.primary } }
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
