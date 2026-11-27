import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import org.kde.taskmanager as TaskManager
import qs.lcars
import qs.services

// Window switcher overlay ("ACTIVE PROCESS MONITOR"): every window on the
// current virtual desktop as an LCARS card, most recently used first. Phase 6a
// in PLAN.md; the sibling of Launcher.qml and built the same way.
//
// QML basics used here (explained once, in this header):
//   - `import qs.lcars` / `qs.services` import this repo's own QML directories:
//     `Label`, `Elbow`... are LCARS components; `Theme`, `Apps`, `Overlays` are
//     singletons (one shared instance, no need to create it).
//   - `id: x` names an object so other code can refer to it.
//   - A property assigned an expression is a binding, re-evaluated automatically
//     whenever anything it reads changes. `readonly property` is set only by its
//     own binding; `required property` must be supplied by the creator (a view
//     fills `modelData`/`index` into each delegate).
//   - `onXChanged: ...` handlers run when property X changes (`onClicked` etc.
//     when a signal fires). `Behavior on x` animates every change of x.
//   - Attached properties (`GridView.isCurrentItem`) are extra per-item values
//     that a parent container adds to its children; the prefix names the type.
//   - Functions are plain JavaScript; `=>` is an arrow function, `a ?? b` means
//     "a unless it is null/undefined".
//   - PanelWindow (Quickshell) is a Wayland layer-shell surface placed by the
//     compositor relative to screen edges: `anchors` choose the edges,
//     `exclusiveZone` the space reserved for other windows (0 = none),
//     WlrLayershell.layer the stacking layer, `namespace` a name for compositor
//     rules and WlrLayershell.keyboardFocus whether it takes the keyboard.
//
// Where it is used: shell.qml creates one instance with
// `Switcher { screen: root.primaryScreen }`. It is driven by
// `Overlays.switcherOpen`, toggled by Meta+X (session/lcars-switcher.desktop →
// `qs ipc -c lcars call switcher toggle`). Overlays.setSwitcher() closes the
// launcher, so only one of the two is ever open.
//
// Keys: type to filter (title, app name or app id), Left/Right/Tab/Shift+Tab
// move through the cards, Up/Down move a row, Enter activates the window,
// Shift+Delete closes it, Esc dismisses. Mouse: click activates, middle click
// closes the window. The same actions are listed in the filter caption.
//
// Window data comes from KWin through libtaskmanager (spike S9 in PLAN.md), the
// same model Plasma's task bar uses; the bottom panel's TaskRow reads it too.
//
// Gotchas:
//   - Taking exclusive keyboard focus deactivates the window that was active, so
//     the active window is recorded when the overlay opens (`focusedRow`); without
//     it, later refreshes would show no window as ACTIVE. The same record decides
//     whether to start on the previous window (like Alt+Tab) or the first one.
//   - `windows` is a plain JS copy of the model rows; a card's `row` is the row in
//     the *unfiltered* TasksModel and is what activate/close need.
//   - Like the launcher, the surface stays `mapped` until the close animation ends.
//   - No left column here: the header uses a thin elbow and a one-rail-wide strip.
PanelWindow {
    id: root

    readonly property bool open: Overlays.switcherOpen
    // Fade/slide phase 0..1; the Behavior animates every change of it.
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }

    // The surface must stay mapped (visible to the compositor) until the close
    // animation finishes; if `visible` followed `open` directly it would vanish
    // instantly. open -> true: mapped at once; open -> false: onProgressChanged
    // unmaps it when `progress` reaches 0 (the `!open` test = only while closing).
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
        // Deferred a tick so the surface is visible before asking for focus.
        Qt.callLater(() => query.forceActiveFocus())
    }
    onProgressChanged: if (progress === 0 && !open) mapped = false

    // libtaskmanager (KDE): the window list as a Qt item model. VirtualDesktopInfo
    // reports the current desktop; TasksModel is the filtered/sorted window list.
    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: tasks
        // One entry per window (no grouping of windows by application).
        groupMode: TaskManager.TasksModel.GroupDisabled
        // Most recently activated first, so row 0 is the current window.
        sortMode: TaskManager.TasksModel.SortLastActivated
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
        // Windows opening/closing or changing title/state: rebuild `windows`.
        onCountChanged: root.refresh()
        onDataChanged: root.refresh()
    }

    // QAbstractItemModel → plain JS rows, so the grid can be filtered by text.
    property var windows: []
    // Model row of the window that was active when the overlay opened (-1 = none).
    // Counted as active in refresh() because the real active flag is lost once
    // this surface takes the keyboard.
    property int focusedRow: -1
    function refresh(): void {
        if (!mapped) return
        // Enum holder for the role numbers used with tasks.data() below.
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
            // Every typed word must occur somewhere in title/app/app id.
            const hay = (w.title + " " + w.app + " " + w.appId).toLowerCase()
            if (terms.every(t => hay.includes(t))) out.push(w)
        }
        // Keep the highlight on the same window if it is still listed
        // (the list changes under the user when titles update).
        const keep = windows[grid.currentIndex]?.row
        windows = out
        if (keep !== undefined) {
            const i = out.findIndex(w => w.row === keep)
            if (i >= 0) grid.currentIndex = i
        }
    }
    // Output name for a window's screen rectangle, matched by its top-left corner.
    function screenName(rect: var): string {
        if (!rect) return ""
        const s = Quickshell.screens.find(s => s.x === rect.x && s.y === rect.y)
        return s ? s.name : ""
    }
    // Icon URL for a window: exact desktop-file id first, then a fuzzy lookup by app name.
    function iconFor(w: var): string {
        const e = DesktopEntries.byId(w.appId) ?? DesktopEntries.heuristicLookup(w.app)
        return e ? Apps.iconSource(e.icon) : ""
    }

    function close(): void { Overlays.setSwitcher(false) }
    // Highlight card i (clamped) and scroll it into view.
    function select(i: int): void {
        grid.currentIndex = Math.max(0, Math.min(i, windows.length - 1))
        grid.positionViewAtIndex(grid.currentIndex, GridView.Contain)
    }
    // Close the overlay first (it gives up the exclusive keyboard focus), then
    // ask KWin to activate the window; `w.row` indexes the unfiltered model.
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
    // Full-screen surface (all four edges); exclusiveZone 0 lets KWin fit it
    // inside the frame's reserved zones, so it covers the application area only.
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-switcher"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Opaque black backdrop that fades in with the overlay.
    Rectangle {
        anchors.fill: parent
        color: Theme.black
        opacity: root.progress
    }

    // Content: fades in while sliding down 24 px (a Translate transform is a
    // purely visual offset that shrinks to 0 as progress reaches 1).
    Item {
        id: panel
        anchors { fill: parent; margins: Theme.px(16) }
        opacity: root.progress
        transform: Translate { y: (1 - root.progress) * -Theme.px(24) }

        // columnWidth = one rail width gives the thin elbow with no label or stardate.
        OverlayHeader {
            id: header
            width: panel.width
            columnWidth: Theme.leftRailWidth
            title: "ACTIVE PROCESS MONITOR"
            // Current desktop's name: look up its id's position in the parallel
            // desktopIds / desktopNames lists (empty until they are known).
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

        // Hairline-outlined area holding the filter field and the card grid; its
        // top edge reaches 24 px up into the header (same layout as the launcher).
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

            // Doubles as the key legend; the other items align to its left edge.
            Label {
                id: filterCaption
                x: Theme.px(28); y: Theme.px(36)
                text: "FILTER · ARROWS/TAB SELECT · ENTER ENGAGE · SHIFT+DEL OR MIDDLE CLICK CLOSE WINDOW · ESC EXIT"
                color: Theme.slate700
                size: Theme.fontLabel
            }
            // Bare single-line text field; `text` is the filter used by refresh().
            TextInput {
                id: query
                anchors { left: filterCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: filterCaption.y + filterCaption.height
                color: Theme.coral
                font.family: Theme.fontFamily
                font.pixelSize: Theme.font(40)
                font.capitalization: Font.AllUppercase
                cursorDelegate: Rectangle { width: Theme.px(3); color: Theme.coral }
                // Re-filter, then start from the first match.
                onTextChanged: { root.refresh(); root.select(0) }

                // Handled keys end with `event.accepted = true`; `default: return`
                // lets everything else (letters, Backspace) edit the filter text.
                Keys.onPressed: event => {
                    // Cards per row, the same formula as GridView.cellWidth below:
                    // Up/Down move by one row's worth of cards.
                    const cols = Math.max(1, Math.floor(grid.width / grid.cellWidth))
                    // Non-zero when Shift is held (modifiers is a bit mask).
                    const shift = event.modifiers & Qt.ShiftModifier
                    switch (event.key) {
                    case Qt.Key_Escape: root.close(); break
                    case Qt.Key_Return:
                    case Qt.Key_Enter: root.activate(grid.currentIndex); break
                    case Qt.Key_Delete:
                        // Plain Delete keeps editing the text; only Shift+Delete closes.
                        if (!shift) return
                        root.closeWindow(grid.currentIndex); break
                    case Qt.Key_Right:
                    case Qt.Key_Tab: root.select(grid.currentIndex + 1); break
                    case Qt.Key_Left:
                    // Shift+Tab arrives as Key_Backtab.
                    case Qt.Key_Backtab: root.select(grid.currentIndex - 1); break
                    case Qt.Key_Down: root.select(grid.currentIndex + cols); break
                    case Qt.Key_Up: root.select(grid.currentIndex - cols); break
                    default: return
                    }
                    event.accepted = true
                }

                // Placeholder shown while the filter is empty.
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

            // GridView lays the delegates out in rows of equal cells and scrolls
            // when there are more than fit; `model` is the `windows` JS array and
            // each delegate gets one entry as `modelData`.
            GridView {
                id: grid
                anchors {
                    left: filterCaption.left; right: parent.right; rightMargin: Theme.px(28)
                    top: underline.bottom; topMargin: Theme.px(16)
                    bottom: parent.bottom; bottomMargin: Theme.px(16)
                }
                clip: true
                model: root.windows
                // As many ~380 px columns as fit (at least one); the cell width
                // then divides the full width evenly, so cards fill each row.
                cellWidth: Math.floor(width / Math.max(1, Math.floor(width / Theme.px(380))))
                cellHeight: Theme.px(124)
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                // GridView.isCurrentItem: true for the card at grid.currentIndex
                // (the keyboard selection). `ink` is the main text colour, inverted
                // to black on the light selected card.
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool current: GridView.isCurrentItem
                    readonly property color ink: current ? Theme.black : Theme.slate300

                    width: grid.cellWidth
                    height: grid.cellHeight

                    // The card is inset from the cell on the right and bottom, which
                    // leaves the gap between neighbouring cards.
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
                        // Loaded asynchronously at 40 px; minimized windows are dimmed.
                        Image {
                            id: icon
                            x: Theme.leftRailWidth + Theme.px(14); y: Theme.px(14)
                            width: Theme.px(40); height: width
                            sourceSize: Qt.size(width, height)
                            source: root.iconFor(cell.modelData)
                            asynchronous: true
                            opacity: cell.modelData.minimized ? 0.5 : 1
                        }
                        // Blue outline placeholder until the icon is ready.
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
                        // Window title: a plain Text (not the uppercase LCARS Label) so
                        // the title keeps its own case, and it may wrap to two lines.
                        // PlainText stops titles being read as rich-text markup.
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
                        // Status line, e.g. "ACTIVE · MINIMIZED · DP-1": the non-empty
                        // parts joined with a dot.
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
                    // Covers the card only; left click activates, middle click closes
                    // the window (the handler gets the pressed button in `event`).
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

                // Empty-state message.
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
