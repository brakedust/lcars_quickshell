// S8: can Quickshell use Plasma's org.kde.taskmanager (TasksModel, VirtualDesktopInfo)?
import Quickshell
import QtQuick
import QtQml.Models
import org.kde.taskmanager as TaskManager

ShellRoot {
    TaskManager.VirtualDesktopInfo {
        id: desktops
        onCurrentDesktopChanged: console.info("S8 desktop changed ->", currentDesktop)
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortVirtualDesktop
        filterByVirtualDesktop: false
        filterByScreen: false
        onActiveTaskChanged: console.info("S8 active task changed")
    }

    Instantiator {
        model: tasks
        delegate: QtObject {
            required property var model
            required property int index
            Component.onCompleted: console.info("S8 task", index, "|", model.AppName, "|", model.display,
                "| active", model.IsActive, "| fullscreen", model.IsFullScreen,
                "| minimized", model.IsMinimized, "| screen", model.ScreenGeometry,
                "| desktops", model.VirtualDesktops)
        }
    }

    Timer {
        interval: 1500; running: true
        onTriggered: console.info("S8 tasks.count =", tasks.count,
            "| desktops", desktops.numberOfDesktops, desktops.desktopNames,
            "| current", desktops.currentDesktop)
    }
}
