import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Application launcher overlay ("APPLICATION ACCESS / RETRIEVAL",
// mockups/ver03/launcher.svg). A full-area overlay on the primary screen that
// covers the application area inside the frame: a search field above a scrolling
// list of matching applications. Phase 6a in PLAN.md.
//
// The chrome is not drawn here. While open, the launcher requests it from Chrome
// (services/Chrome.qml): the frame's left rail shows the category buttons and the
// actions, and its top panel shows the title and counter. See tool-window-chrome-plan.md.
//
// Where it is used: shell.qml creates one instance with
// `Launcher { screen: root.primaryScreen }`. Nothing is passed in; it is driven
// entirely by `Overlays.launcherOpen`, which is flipped by:
//   - the Meta+Space shortcut, via `qs ipc -c lcars call launcher toggle`
//     (the IpcHandler "launcher" in shell.qml),
//   - a click on the ACCESS elbow of the frame (Frame.qml),
//   - this file's own `close()` (Esc, Enter, clicking a row, ESC CLOSE button).
// Overlays.setLauncher() also closes the switcher, so only one is ever open.
//
// Data comes from the Apps service: `Apps.groups` (categories), `Apps.search()`
// (fuzzy scoring) and `Apps.launch()`. Entries flagged `lcars: true` are the
// shell's own tools and run in-process instead of starting a desktop file.
//
// Keys (handled by the search field): type to filter, Up/Down and PageUp/PageDown
// move the selection, Tab / Shift+Tab change category, Enter launches, Esc closes.
//
// Gotchas:
//   - The surface is not simply `visible: open`; it stays mapped until the close
//     animation ends (see `mapped`).
//   - While open it holds Exclusive keyboard focus, so typing always reaches the
//     search field no matter what was focused before.
//
// QML basics used in this file (explained once here, not at every use):
//   - `import qs.lcars` / `qs.services` pull in this repo's own QML directories
//     (shell/lcars, shell/services). So `Button`, `Label`, `Elbow` are the LCARS
//     versions, and `Theme`, `Apps`, `Overlays` are singletons (one shared
//     instance, visible everywhere without being created).
//   - `id: x` names an object so other code can refer to it as `x`.
//   - A property assigned an expression is a *binding*: it is re-evaluated
//     automatically whenever any property it reads changes. No manual updates.
//   - `onFooChanged: ...` is a handler that runs when property `foo` changes
//     (likewise `onClicked`, `onTextChanged`). `signal`s are events like these.
//   - Declarations: `property T x` is a read/write property, `readonly property`
//     can only be set by its own binding, `required property` must be supplied
//     by whoever creates the object (delegates get theirs from the view).
//   - Attached properties such as `Layout.fillWidth` or `ListView.isCurrentItem`
//     are extra per-item properties that a parent container (a layout, a view)
//     adds to its children; the prefix names the container type.
//   - Functions are plain JavaScript; `=>` is JS arrow-function syntax, and
//     `a ?? b` means "a, unless a is null/undefined".
PanelWindow {
    // PanelWindow (from Quickshell) is a Wayland layer-shell surface: a window
    // that is placed by the compositor relative to screen edges instead of being
    // a normal movable window. Its main settings (all set below):
    //   anchors        which screen edges it sticks to (all four = fill the screen)
    //   exclusiveZone  space it reserves so other windows avoid it (0 = none)
    //   WlrLayershell.layer          stacking layer (Background < Bottom < Top < Overlay)
    //   WlrLayershell.namespace      a name the compositor can match rules against
    //   WlrLayershell.keyboardFocus  whether it takes the keyboard
    id: root

    readonly property bool open: Overlays.launcherOpen && Config.launcherStyle === "lcars"

    // 0..1 animation phase of the fade/slide. It follows `open` through the
    // Behavior: a Behavior intercepts every change of that property and animates
    // it to the new value over animNormal ms instead of jumping.
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }

    // The window must stay mapped (visible to the compositor) until the close
    // animation has finished. If `visible` simply followed `open`, the surface
    // would vanish instantly and the fade-out would never be seen. Sequence:
    //   open -> true : mapped = true at once, progress animates 0 -> 1
    //   open -> false: mapped stays true while progress animates 1 -> 0;
    //                  onProgressChanged unmaps it when it reaches 0
    // The `!open` test makes sure we only unmap while closing, never while opening.
    property bool mapped: false
    onOpenChanged: {
        if (!open) {
            Chrome.release("launcher")   // the panels swap back while the window fades out
            return
        }
        Chrome.request("launcher", { rail: [categoriesPart, actionsPart], topPanel: [headerPart] })
        mapped = true
        // Start every session from a clean state.
        query.text = ""
        groupIndex = 0
        select(0)
        // Deferred one event-loop turn so the surface exists and is visible
        // before we ask for keyboard focus.
        Qt.callLater(() => query.forceActiveFocus())
    }
    onProgressChanged: {
        if (progress === 0 && !open) mapped = false
    }

    // A newer overlay took the chrome (newest wins, decision D3): close.
    Connections {
        target: Chrome
        function onDisplaced(id: string): void { if (id === "launcher") root.close() }
    }

    // Selected category: index into Apps.groups (0 = ALL).
    property int groupIndex: 0
    readonly property var group: Apps.groups[groupIndex] ?? null
    // Fuzzy search wiring: this binding reads query.text and `group`, so the
    // list refilters on every keystroke or category change. While unmapped it
    // is an empty list, so the search does not run when nobody can see it.
    readonly property var results: mapped ? Apps.search(query.text, group) : []

    function close(): void { Overlays.setLauncher(false) }
    // Move the highlight to row i (clamped to the list) and scroll it into view.
    // `Contain` scrolls only as far as needed rather than centring the row.
    function select(i: int): void {
        list.currentIndex = Math.max(0, Math.min(i, results.length - 1))
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }
    // Next/previous category, wrapping around at both ends.
    function cycleGroup(delta: int): void {
        const n = Apps.groups.length
        groupIndex = (groupIndex + delta + n) % n
        select(0)
    }
    function launchCurrent(): void {
        const e = results[list.currentIndex]
        if (!e) return
        Apps.launch(e)
        close()
    }

    // Chrome parts (Chrome.request). Components, so the frame can create each one inside
    // its own panel. They read this window's state directly through `root`, `query`.
    Component {
        id: categoriesPart
        Applet {
            vertical: true
            segmentColor: Theme.white
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.gap
                Repeater {
                    model: Apps.groups
                    delegate: Button {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: Theme.px(36)
                        labelSize: Theme.fontBody
                        label: modelData.label
                        active: index === root.groupIndex
                        onClicked: { root.groupIndex = index; root.select(0); query.forceActiveFocus() }
                    }
                }
            }
        }
    }
    Component {
        id: actionsPart
        Applet {
            vertical: true
            segmentColor: Theme.slate700
            Layout.fillHeight: true
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.gap
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.slate900
                    Layout.minimumHeight: matchLabel.height + Theme.labelPadding * 2
                    Label {
                        id: matchLabel
                        anchors { bottom: parent.bottom; left: parent.left; margins: Theme.labelPadding }
                        text: (query.text ? "FUZZY MATCH · " : "LISTED · ") + root.results.length
                        color: Theme.blue
                        size: Theme.fontLabel
                    }
                }
                Button {
                    Layout.fillWidth: true
                    label: "ESC CLOSE"
                    labelSize: Theme.fontBody
                    onClicked: root.close()
                }
                Button {
                    Layout.fillWidth: true
                    label: "ENTER LAUNCH"
                    labelSize: Theme.fontBody
                    primary: true
                    enabled: root.results.length > 0
                    onClicked: root.launchCurrent()
                }
            }
        }
    }
    Component {
        id: headerPart
        Applet {
            Layout.fillWidth: true
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.px(24)
                Label {
                    text: "APPLICATION ACCESS / RETRIEVAL"
                    color: Theme.blue
                    size: Theme.font(30)
                }
                Label {
                    text: "USER AUTHORIZATION CODE ACCEPTED"
                    color: Theme.blueDim
                    size: Theme.fontBody
                }
                Item { Layout.fillWidth: true }
                Box {
                    implicitWidth: Theme.px(150)
                    implicitHeight: Theme.px(30)
                    label: Apps.entries.length + " ENTRIES"
                }
            }
        }
    }

    visible: mapped
    // Anchored to all four edges = as large as the screen allows. With
    // exclusiveZone 0 the surface reserves no space of its own, and KWin fits it
    // inside the zones the frame reserves, so it covers just the application
    // area and the frame stays visible around it.
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-launcher"
    // Exclusive = all key presses go to this surface while it is open.
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Opaque black backdrop (fades with progress) that hides the wallpaper and
    // any windows underneath, so the overlay reads as a separate LCARS screen.
    Rectangle {
        anchors.fill: parent
        color: Theme.black
        opacity: root.progress
    }

    // Everything visible lives in this Item: inset 16 px from the surface edge,
    // fading in and sliding down 24 px (a `Translate` transform is a purely
    // visual offset) as `progress` goes 0 -> 1.
    Item {
        id: panel
        anchors { fill: parent; margins: Theme.px(16) }
        opacity: root.progress
        transform: Translate { y: (1 - root.progress) * -Theme.px(24) }

        // ---- search + results inside a hairline frame --------------
        // The well fills the application area. The rail and the title are chrome (see the parts above).
        Rectangle {
            id: well
            anchors.fill: parent
            color: "transparent"
            radius: Theme.hairlineRadius
            border.width: Theme.borderWidth
            border.color: Theme.hairline

            Label {
                id: searchCaption
                x: Theme.px(28); y: Theme.px(36)
                text: "SEARCH · TAB CATEGORY"
                color: Theme.slate700
                size: Theme.fontLabel
            }
            // TextInput is Qt's bare single-line text field (no frame, no styling),
            // which is why the caption, underline and placeholder are separate
            // items. The search is driven by its `text` property (see `results`).
            // Items below align to the caption's left edge via `searchCaption.left`.
            TextInput {
                id: query
                anchors { left: searchCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: searchCaption.y + searchCaption.height
                color: Theme.coral
                font.family: Theme.fontFamily
                font.pixelSize: Theme.font(40)
                // Display only: `text` keeps the case typed; Apps.search lowercases it.
                font.capitalization: Font.AllUppercase
                cursorDelegate: Rectangle { width: Theme.px(3); color: Theme.coral }
                selectByMouse: true
                // Any edit: jump back to the best (first) match.
                onTextChanged: root.select(0)

                // Keys.onPressed: raw key handler for this item. `event.key` is a
                // Qt.Key_* code. Handled keys set `event.accepted = true` (after the
                // switch) so nothing else sees them; `default: return` skips that,
                // leaving ordinary characters and Backspace to the TextInput itself.
                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape: root.close(); break
                    // Return is the main key, Enter the keypad one; both launch.
                    case Qt.Key_Return:
                    case Qt.Key_Enter: root.launchCurrent(); break
                    case Qt.Key_Down: root.select(list.currentIndex + 1); break
                    case Qt.Key_Up: root.select(list.currentIndex - 1); break
                    case Qt.Key_PageDown: root.select(list.currentIndex + 8); break
                    case Qt.Key_PageUp: root.select(list.currentIndex - 8); break
                    case Qt.Key_Tab: root.cycleGroup(1); break
                    // Shift+Tab arrives as Key_Backtab, not Key_Tab.
                    case Qt.Key_Backtab: root.cycleGroup(-1); break
                    default: return
                    }
                    event.accepted = true
                }

                // Placeholder: a child of the TextInput, shown only while it is empty.
                Label {
                    visible: query.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AWAITING INPUT"
                    color: Theme.slate900
                    size: Theme.font(40)
                }
            }
            // Line under the search field, 6 px below it.
            Rectangle {
                id: underline
                anchors { left: searchCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: query.y + query.height + Theme.px(6)
                height: Theme.px(2)
                color: Theme.slate700
            }

            // ListView shows a scrollable list, creating delegates only for the rows
            // that are on screen. `model` is the JS array of results; each delegate
            // gets one entry as `modelData`. Filling the space below the underline
            // is done with anchors on three sides plus margins.
            ListView {
                id: list
                anchors {
                    left: searchCaption.left; right: parent.right; rightMargin: Theme.px(28)
                    top: underline.bottom; topMargin: Theme.px(16)
                    bottom: parent.bottom; bottomMargin: Theme.px(16)
                }
                clip: true
                spacing: Theme.gap
                model: root.results
                // StopAtBounds: no elastic overscroll. highlightMoveDuration 0: any
                // follow-the-current-item movement is instant, not animated.
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                // `currentIndex` is the keyboard selection (set by root.select());
                // the attached property ListView.isCurrentItem tells each delegate
                // whether it is that row.
                // Each application is three pills sharing one tone: icon (left
                // rounded), name (square), description (right rounded). Tones
                // rotate blue, blue dim, grey by row so neighbours differ.
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    readonly property int tone: index % 3
                    readonly property color pillColor: tone === 0 ? Theme.blue : tone === 1 ? Theme.blueDim : Theme.slate700
                    readonly property color inkColor: tone === 0 ? Theme.black : tone === 1 ? Theme.blue : Theme.slate100

                    width: Math.min(list.width, root.screen.width / 2)
                    height: Theme.px(52)
                    opacity: current || mouse.containsMouse ? 1 : 0.6

                    Row {
                        anchors.fill: parent
                        spacing: Theme.gap

                        // Left pill: rounded on the outer (left) end, holds the icon.
                        Item {
                            id: iconPill
                            width: Theme.px(64)
                            height: row.height
                            Rectangle {
                                anchors.fill: parent
                                color: row.pillColor
                                topLeftRadius: height * 0.5
                                bottomLeftRadius: height * 0.5
                            }
                            // Icon is loaded in the background at exactly 32 px (`sourceSize`
                            // limits the decode size). Apps.iconSource resolves a theme icon
                            // name or absolute path to a URL.
                            Image {
                                id: icon
                                anchors.centerIn: parent
                                width: Theme.px(32); height: width
                                sourceSize: Qt.size(width, height)
                                source: Apps.iconSource(row.modelData.icon)
                                asynchronous: true
                            }
                            // Outline stands in until the icon is loaded (or if it has none).
                            Rectangle {
                                visible: icon.status !== Image.Ready
                                anchors.centerIn: parent
                                width: Theme.px(32); height: width
                                color: "transparent"
                                border.width: Theme.borderWidth
                                border.color: row.inkColor
                            }
                        }

                        // Middle pill: square ends, holds the application name. Fixed width
                        // for every row; longer names are clipped.
                        Rectangle {
                            id: namePill
                            height: row.height
                            width: Math.round(row.width * 0.4)
                            clip: true
                            color: row.pillColor
                            Label {
                                id: nameLabel
                                anchors { left: parent.left; leftMargin: Theme.labelPadding; verticalCenter: parent.verticalCenter }
                                width: namePill.width - Theme.labelPadding * 2
                                text: row.modelData.name
                                size: Theme.fontHeadline
                                color: row.inkColor
                                font.weight: row.current ? Font.DemiBold : Font.Medium
                            }
                        }

                        // Right pill: rounded on the outer (right) end, holds the description and code.
                        Item {
                            id: descPill
                            width: Math.max(0, row.width - iconPill.width - namePill.width - Theme.gap * 2)
                            height: row.height
                            Rectangle {
                                anchors.fill: parent
                                color: row.pillColor
                                topRightRadius: height / 2
                                bottomRightRadius: height / 2
                            }
                            Label {
                                anchors { left: parent.left; leftMargin: Theme.px(16); right: code.left; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
                                text: row.modelData.genericName || row.modelData.comment
                                size: Theme.fontBody
                                color: row.inkColor
                            }
                            Label {
                                id: code
                                anchors { right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
                                text: Apps.code(row.modelData)
                                size: Theme.fontLabel
                                color: row.inkColor
                            }
                        }
                    }

                    // Whole row is clickable. Clicking selects the row, then launches it.
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { list.currentIndex = row.index; root.launchCurrent() }
                    }
                }

                // Empty-state message (centred in the list area).
                Label {
                    visible: list.count === 0
                    anchors.centerIn: parent
                    text: "NO MATCHING ENTRIES"
                    color: Theme.red
                    size: Theme.fontHeadline
                }
            }
        }
    }
}
