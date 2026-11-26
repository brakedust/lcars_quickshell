// S12 + S15: exclusive zone → maximized window resize; fullscreen vs layer Top.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQml.Models
import org.kde.taskmanager as TaskManager

ShellRoot {
    id: root
    property int zone: 60
    readonly property int testPid: Number(Quickshell.env("S12_PID"))

    PanelWindow {
        anchors { top: true; left: true; right: true }
        implicitHeight: 60
        exclusiveZone: root.zone
        color: "#6D748C"
        WlrLayershell.layer: WlrLayer.Top
        Text { anchors.centerIn: parent; text: "S12 TEST BAR · ZONE " + root.zone; color: "black"; font.family: "Antonio"; font.pixelSize: 28 }
    }

    TaskManager.TasksModel { id: tasks; groupMode: TaskManager.TasksModel.GroupDisabled; filterByVirtualDesktop: false }

    Instantiator {
        model: tasks
        delegate: QtObject {
            required property var model
            required property int index
            readonly property bool isTest: model.AppPid === root.testPid
            readonly property rect geo: model.Geometry
            readonly property bool maxed: model.IsMaximized
            readonly property bool full: model.IsFullScreen
            onGeoChanged: if (isTest) console.info("S12 geometry", geo.x, geo.y, geo.width, "x", geo.height, "| zone", root.zone, "| max", maxed, "| full", full)
            Component.onCompleted: if (isTest) {
                console.info("S12 found test window:", model.display)
                if (!maxed) tasks.requestToggleMaximized(tasks.makeModelIndex(index))
            }
            function toggleFullscreen() { tasks.requestToggleFullScreen(tasks.makeModelIndex(index)) }
        }
        onObjectAdded: (i, o) => { if (o.isTest) root.testTask = o }
    }
    property var testTask: null

    IpcHandler {
        target: "s12"
        function setZone(z: int): void { root.zone = z; console.info("S12 zone set to", z) }
        function fullscreen(): void { if (root.testTask) root.testTask.toggleFullscreen() }
    }
}
