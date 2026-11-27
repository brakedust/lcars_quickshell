import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import org.kde.taskmanager as TaskManager
import qs.lcars
import qs.services

// Window switcher overlay (Meta+X): every window on the current desktop as an
// LCARS card, most recently used first. Type to filter, arrows to move,
// Enter to activate, Shift+Delete to close, Esc to dismiss.
// Window data comes from KWin through libtaskmanager (spike S9), the same
// model Plasma's task bar uses.
PanelWindow {
    id: root

    readonly property bool open: Overlays.switcherOpen
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }

    property bool mapped: false
    onOpenChanged: {
        if (!open) return
        mapped = true
        query.text = ""
        focusedRow = -1
        refresh()
        // Taking keyboard focus deactivates the window below, so remember it now.
        // Index 0 is that window; start on the previous one, like Alt+Tab.
        focusedRow = windows.length > 0 && windows[0].active ? windows[0].row : -1
        select(focusedRow >= 0 && windows.length > 1 ? 1 : 0)
        Qt.callLater(() => query.forceActiveFocus())
    }
    onProgressChanged: if (progress === 0 && !open) mapped = false

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortLastActivated
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
        onCountChanged: root.refresh()
        onDataChanged: root.refresh()
    }

    // QAbstractItemModel → plain JS rows, so the grid can be filtered by text.
    property var windows: []
    property int focusedRow: -1
    function refresh(): void {
        if (!mapped) return
        const R = TaskManager.AbstractTasksModel
        const terms = query.text.toLowerCase().split(/\s+/).filter(t => t !== "")
        const out = []
        for (let i = 0; i < tasks.rowCount(); i++) {
            const ix = tasks.index(i, 0)
            const w = {
                row: i,
                title: tasks.data(ix, Qt.DisplayRole) ?? "",
                app: tasks.data(ix, R.AppName) ?? "",
                appId: tasks.data(ix, R.AppId) ?? "",
                active: !!tasks.data(ix, R.IsActive) || i === focusedRow,
                minimized: !!tasks.data(ix, R.IsMinimized),
                fullscreen: !!tasks.data(ix, R.IsFullScreen),
                screen: screenName(tasks.data(ix, R.ScreenGeometry))
            }
            const hay = (w.title + " " + w.app + " " + w.appId).toLowerCase()
            if (terms.every(t => hay.includes(t))) out.push(w)
        }
        const keep = windows[grid.currentIndex]?.row
        windows = out
        if (keep !== undefined) {
            const i = out.findIndex(w => w.row === keep)
            if (i >= 0) grid.currentIndex = i
        }
    }
    function screenName(rect: var): string {
        if (!rect) return ""
        const s = Quickshell.screens.find(s => s.x === rect.x && s.y === rect.y)
        return s ? s.name : ""
    }
    function iconFor(w: var): string {
        const e = DesktopEntries.byId(w.appId) ?? DesktopEntries.heuristicLookup(w.app)
        return e ? Apps.iconSource(e.icon) : ""
    }

    function close(): void { Overlays.setSwitcher(false) }
    function select(i: int): void {
        grid.currentIndex = Math.max(0, Math.min(i, windows.length - 1))
        grid.positionViewAtIndex(grid.currentIndex, GridView.Contain)
    }
    function activate(i: int): void {
        const w = windows[i]
        if (!w) return
        close()
        tasks.requestActivate(tasks.makeModelIndex(w.row))
    }
    function closeWindow(i: int): void {
        const w = windows[i]
        if (w) tasks.requestClose(tasks.makeModelIndex(w.row))
    }

    visible: mapped
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-switcher"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: Theme.black
        opacity: root.progress
    }

    Item {
        id: panel
        anchors { fill: parent; margins: Theme.px(16) }
        opacity: root.progress
        transform: Translate { y: (1 - root.progress) * -Theme.px(24) }

        OverlayHeader {
            id: header
            width: panel.width
            columnWidth: Theme.leftRailWidth
            title: "ACTIVE PROCESS MONITOR"
            subtitle: "SELECT DESTINATION · "
                      + (desktops.desktopNames[desktops.desktopIds.indexOf(desktops.currentDesktop)] ?? "")
            counter: root.windows.length + " WINDOWS"
        }

        // Thin strip continuing the elbow's arm down the left side.
        Rectangle {
            y: header.height + Theme.gap
            width: Theme.leftRailWidth
            height: panel.height - y
            color: Theme.slate500
        }

        Rectangle {
            id: well
            x: Theme.leftRailWidth + Theme.px(12)
            y: header.height - Theme.px(24)
            width: panel.width - x
            height: panel.height - y
            color: "transparent"
            radius: Theme.hairlineRadius
            border.width: Theme.borderWidth
            border.color: Theme.hairline

            Label {
                id: filterCaption
                x: Theme.px(28); y: Theme.px(36)
                text: "FILTER · ARROWS/TAB SELECT · ENTER ENGAGE · SHIFT+DEL OR MIDDLE CLICK CLOSE WINDOW · ESC EXIT"
                color: Theme.slate700
                size: Theme.fontLabel
            }
            TextInput {
                id: query
                anchors { left: filterCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: filterCaption.y + filterCaption.height
                color: Theme.coral
                font.family: Theme.fontFamily
                font.pixelSize: Theme.font(40)
                font.capitalization: Font.AllUppercase
                cursorDelegate: Rectangle { width: Theme.px(3); color: Theme.coral }
                onTextChanged: { root.refresh(); root.select(0) }

                Keys.onPressed: event => {
                    const cols = Math.max(1, Math.floor(grid.width / grid.cellWidth))
                    const shift = event.modifiers & Qt.ShiftModifier
                    switch (event.key) {
                    case Qt.Key_Escape: root.close(); break
                    case Qt.Key_Return:
                    case Qt.Key_Enter: root.activate(grid.currentIndex); break
                    case Qt.Key_Delete:
                        if (!shift) return
                        root.closeWindow(grid.currentIndex); break
                    case Qt.Key_Right:
                    case Qt.Key_Tab: root.select(grid.currentIndex + 1); break
                    case Qt.Key_Left:
                    case Qt.Key_Backtab: root.select(grid.currentIndex - 1); break
                    case Qt.Key_Down: root.select(grid.currentIndex + cols); break
                    case Qt.Key_Up: root.select(grid.currentIndex - cols); break
                    default: return
                    }
                    event.accepted = true
                }

                Label {
                    visible: query.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "ALL WINDOWS"
                    color: Theme.slate900
                    size: Theme.font(40)
                }
            }
            Rectangle {
                id: underline
                anchors { left: filterCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: query.y + query.height + Theme.px(6)
                height: Theme.px(2)
                color: Theme.slate700
            }

            GridView {
                id: grid
                anchors {
                    left: filterCaption.left; right: parent.right; rightMargin: Theme.px(28)
                    top: underline.bottom; topMargin: Theme.px(16)
                    bottom: parent.bottom; bottomMargin: Theme.px(16)
                }
                clip: true
                model: root.windows
                cellWidth: Math.floor(width / Math.max(1, Math.floor(width / Theme.px(380))))
                cellHeight: Theme.px(124)
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool current: GridView.isCurrentItem
                    readonly property color ink: current ? Theme.black : Theme.slate300

                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        id: card
                        anchors { fill: parent; rightMargin: Theme.gap; bottomMargin: Theme.gap }
                        color: cell.current ? Theme.slate100 : mouse.containsMouse ? Theme.slate900 : "transparent"
                        border.width: cell.current ? 0 : Theme.borderWidth
                        border.color: Theme.slate700

                        // Left strip: coral for the active window, dim for minimized.
                        Rectangle {
                            width: Theme.leftRailWidth
                            height: parent.height
                            color: cell.modelData.active ? Theme.coral
                                 : cell.modelData.minimized ? Theme.slate900 : Theme.slate500
                        }
                        Image {
                            id: icon
                            x: Theme.leftRailWidth + Theme.px(14); y: Theme.px(14)
                            width: Theme.px(40); height: width
                            sourceSize: Qt.size(width, height)
                            source: root.iconFor(cell.modelData)
                            asynchronous: true
                            opacity: cell.modelData.minimized ? 0.5 : 1
                        }
                        Rectangle {
                            visible: icon.status !== Image.Ready
                            anchors.fill: icon
                            color: "transparent"
                            border.width: Theme.borderWidth
                            border.color: Theme.blue
                        }
                        Label {
                            id: appName
                            anchors { left: icon.right; leftMargin: Theme.px(12); right: parent.right; rightMargin: Theme.px(12) }
                            y: icon.y - Theme.px(4)
                            text: cell.modelData.app
                            size: Theme.fontHeadline
                            color: cell.current ? Theme.black : Theme.coral
                            font.weight: cell.current ? Font.DemiBold : Font.Medium
                        }
                        Text {
                            anchors { left: appName.left; right: appName.right; top: appName.bottom }
                            text: cell.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            color: cell.ink
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontBody
                        }
                        Label {
                            anchors { right: parent.right; bottom: parent.bottom; margins: Theme.px(8) }
                            text: [cell.modelData.active ? "ACTIVE" : "",
                                   cell.modelData.minimized ? "MINIMIZED" : "",
                                   cell.modelData.fullscreen ? "FULLSCREEN" : "",
                                   cell.modelData.screen].filter(s => s).join(" · ")
                            size: Theme.fontMicro
                            color: cell.current ? Theme.black : Theme.slate700
                        }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: card
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => {
                            if (event.button === Qt.MiddleButton) root.closeWindow(cell.index)
                            else root.activate(cell.index)
                        }
                    }
                }

                Label {
                    visible: grid.count === 0
                    anchors.centerIn: parent
                    text: "NO MATCHING WINDOWS"
                    color: Theme.red
                    size: Theme.fontHeadline
                }
            }
        }
    }
}
