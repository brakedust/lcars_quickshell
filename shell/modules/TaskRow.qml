import Quickshell
import QtQuick
import QtQuick.Layouts
import org.kde.taskmanager as TaskManager
import qs.lcars
import qs.services

// Task buttons for one screen's bottom edge: windows on this screen and the
// current desktop, in launch order. Click activates (or minimizes the active
// window), middle click closes. Buttons shrink to share the available width.
Item {
    id: root

    required property ShellScreen screen

    Layout.fillHeight: true
    // Wants room for every button at full width; shrinks when the panel is short.
    readonly property int count: tasks.count
    implicitWidth: count === 0 ? 0 : count * Theme.px(190) + (count - 1) * Theme.gap

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortManual
        filterByScreen: true
        screenGeometry: Qt.rect(root.screen.x, root.screen.y, root.screen.width, root.screen.height)
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
    }

    readonly property int buttonWidth: tasks.count === 0 ? 0
        : Math.min(Theme.px(190), Math.floor((width - (tasks.count - 1) * Theme.gap) / tasks.count))

    Row {
        height: parent.height
        spacing: Theme.gap

        Repeater {
            model: tasks
            delegate: Button {
                id: task
                required property int index
                // Roles are capitalised (AppName, IsActive…), which QML does not
                // allow as property names, so read them through `model`.
                required property var model

                width: root.buttonWidth
                height: root.height
                labelSize: Theme.fontBody
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                label: model.AppName || model.display
                active: model.IsActive
                opacity: model.IsMinimized ? 0.55 : 1
                onClicked: {
                    const ix = tasks.makeModelIndex(index)
                    if (model.IsActive) tasks.requestToggleMinimized(ix)
                    else tasks.requestActivate(ix)
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.MiddleButton
                    onClicked: tasks.requestClose(tasks.makeModelIndex(task.index))
                }
            }
        }
    }
}
