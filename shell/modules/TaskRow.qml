import Quickshell
import QtQuick
import QtQuick.Layouts
import org.kde.taskmanager as TaskManager
import qs.lcars
import qs.services

// Task buttons for one screen's bottom frame edge (Frame.qml puts it in an Applet): one button
// per window on this screen and the current virtual desktop, in launch order. Left click
// activates the window (or minimizes it when it is already the active one), middle click
// closes it. Minimized windows are drawn dimmed; the active one is lit.
//
// Input: `screen` (the ShellScreen to list windows for). The data comes from KDE's
// libtaskmanager (`org.kde.taskmanager`), the same model Plasma's own task manager uses.
//
// Width behaviour: `implicitWidth` is what the row would like (every button at full width), so
// the Applet and the rail's applet segment hug the buttons exactly and grow with each window.
// When the panel runs out of space the layout gives the row less than that, and the buttons
// shrink equally (`buttonWidth`).
Item {
    id: root

    required property ShellScreen screen
    // Horizontal (a row of buttons, bottom edge) or vertical (a column of name rows, left column).
    property bool vertical: false

    // Layout.* are attached properties: hints that the parent layout (the Applet's) reads.
    Layout.fillHeight: !vertical
    Layout.fillWidth: vertical
    // Wants room for every button at full width; shrinks when the panel is short.
    readonly property int count: tasks.count
    implicitWidth: vertical ? 0 : count === 0 ? 0 : count * Theme.px(190) + (count - 1) * Theme.gap
    implicitHeight: vertical ? count * Theme.rowHeight + Math.max(0, count - 1) * Theme.gap : 0

    // The current virtual desktop (a KWin concept), used by the filter below.
    TaskManager.VirtualDesktopInfo { id: desktops }
    // The window list. Each row is one window; its data is exposed as named "roles"
    // (AppName, IsActive, IsMinimized, …) that the delegate reads through `model`.
    TaskManager.TasksModel {
        id: tasks
        // GroupDisabled: one entry per window, no grouping. SortManual: keep launch order.
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortManual
        filterByScreen: true
        screenGeometry: Qt.rect(root.screen.x, root.screen.y, root.screen.width, root.screen.height)
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
    }

    // Width of each button: full size, or an equal share of the width actually given to this
    // item (minus the gaps) when that is smaller. `width` is set by the layout, not by us.
    readonly property int buttonWidth: tasks.count === 0 ? 0
        : Math.min(Theme.px(190), Math.floor((width - (tasks.count - 1) * Theme.gap) / tasks.count))

    // One column (vertical) or one row (horizontal) of buttons.
  Grid {
        columns: root.vertical ? 1 : Math.max(1, tasks.count)
        height: root.vertical ? root.implicitHeight : root.height
        width: root.width
        spacing: Theme.gap

        // One Button per window. `index` is the row number and `model` gives access to the
        // roles of that row (both provided by the Repeater, hence `required`).
        Repeater {
            model: tasks
            delegate: Button {
                id: task
                required property int index
                // Roles are capitalised (AppName, IsActive…), which QML does not
                // allow as property names, so read them through `model`.
                required property var model

                width: root.vertical ? root.width : root.buttonWidth
                height: root.vertical ? Theme.rowHeight : root.height
                labelSize: Theme.fontBody
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                label: model.AppName || model.display
                active: model.IsActive
                opacity: model.IsMinimized ? 0.55 : 1
                // The model's methods take a QModelIndex, which `makeModelIndex` builds from
                // the row number.
                onClicked: {
                    const ix = tasks.makeModelIndex(index)
                    if (model.IsActive) tasks.requestToggleMinimized(ix)
                    else tasks.requestActivate(ix)
                }

                // Middle click only: it accepts just that button, so left clicks still
                // reach the Button's own mouse handling underneath.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.MiddleButton
                    onClicked: tasks.requestClose(tasks.makeModelIndex(task.index))
                }
            }
        }
    }
}
