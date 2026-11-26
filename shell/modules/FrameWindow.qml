import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.lcars
import qs.services

// One edge of the frame as a layer-shell panel, with the auto-hide transition.
//
// The frame mode (Config.frameMode: full | rails | hidden) decides which content
// is shown and how much screen the edge reserves (its exclusive zone). A mode
// change plays as: slide the current content out → switch mode (window size and
// exclusive zone change once, so maximized windows resize once — spike S12) →
// slide the new content in.
PanelWindow {
    id: win

    required property string edge                    // top | bottom | left
    property int fullSize: Theme.frameEdgeHeight
    property int railSize: Theme.railZone
    property Component fullContent
    property Component railContent

    readonly property string target: Config.frameMode
    property string current: "full"
    property real slide: 0                             // 0 = shown, 1 = slid out

    readonly property bool horizontal: edge !== "left"
    readonly property int size: current === "full" ? fullSize : current === "rails" ? railSize : 0

    anchors {
        top: edge !== "bottom"
        bottom: edge !== "top"
        left: true
        right: edge !== "left"
    }
    implicitHeight: horizontal ? size : 0
    implicitWidth: horizontal ? 0 : size
    exclusiveZone: size
    visible: current !== "hidden"
    color: Theme.black
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-frame-" + edge

    Component.onCompleted: current = target
    onTargetChanged: if (target !== current || transition.running) transition.restart()

    SequentialAnimation {
        id: transition
        NumberAnimation { target: win; property: "slide"; to: 1; duration: Theme.animNormal; easing.type: Easing.InCubic }
        ScriptAction { script: win.current = win.target }
        NumberAnimation { target: win; property: "slide"; to: 0; duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    Item {
        anchors.fill: parent
        clip: true

        Loader {
            width: parent.width
            height: parent.height
            x: win.edge === "left" ? -win.slide * width : 0
            y: win.edge === "top" ? -win.slide * height : win.edge === "bottom" ? win.slide * height : 0
            sourceComponent: win.current === "full" ? win.fullContent
                           : win.current === "rails" ? win.railContent : null
        }
    }
}
