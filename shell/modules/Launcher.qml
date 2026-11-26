import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Application access (mockups/ver03/launcher.svg). Fills the application area
// of the primary screen: exclusiveZone 0 makes KWin fit the surface inside the
// frame's exclusive zones. Keyboard focus is Exclusive while open, so typing
// goes straight to the search field.
PanelWindow {
    id: root

    readonly property bool open: Overlays.launcherOpen
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }

    // Stay mapped until the close animation has finished (see PLAN.md lessons).
    property bool mapped: false
    onOpenChanged: {
        if (!open) return
        mapped = true
        query.text = ""
        groupIndex = 0
        select(0)
        Qt.callLater(() => query.forceActiveFocus())
    }
    onProgressChanged: if (progress === 0 && !open) mapped = false

    property int groupIndex: 0
    readonly property var group: Apps.groups[groupIndex] ?? null
    readonly property var results: mapped ? Apps.search(query.text, group) : []

    function close(): void { Overlays.setLauncher(false) }
    function select(i: int): void {
        list.currentIndex = Math.max(0, Math.min(i, results.length - 1))
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }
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

    visible: mapped
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-launcher"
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

        readonly property int headerHeight: header.height

        OverlayHeader {
            id: header
            width: panel.width
            elbowLabel: "ACCESS"
            title: "APPLICATION ACCESS / RETRIEVAL"
            subtitle: "USER AUTHORIZATION CODE ACCEPTED"
            counter: Apps.apps.length + " ENTRIES"
        }

        // ---- left column: categories, library panel, actions --------------
        ColumnLayout {
            id: column
            y: panel.headerHeight + Theme.gap
            width: Theme.columnWidth
            height: panel.height - y
            spacing: Theme.gap

            RowLayout {
                spacing: Theme.gap
                Layout.fillHeight: false   // the strip's fillHeight would otherwise stretch this row
                Rectangle { Layout.preferredWidth: Theme.stripWidth; Layout.fillHeight: true; color: Theme.white }
                ColumnLayout {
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
            RowLayout {
                spacing: Theme.gap
                Layout.fillHeight: true
                Rectangle { Layout.preferredWidth: Theme.stripWidth; Layout.fillHeight: true; color: Theme.slate700 }
                ColumnLayout {
                    spacing: Theme.gap
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: Theme.slate900
                        Layout.minimumHeight: matchLabel.height + Theme.labelPadding * 2
                        // Title only when the categories leave room for it.
                        Label {
                            visible: parent.height > Theme.px(70)
                            anchors { top: parent.top; right: parent.right; margins: Theme.labelPadding }
                            text: "LIBRARY ACCESS"
                            size: Theme.fontBody
                        }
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
                        alert: true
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

        // ---- right: search + results inside a hairline frame --------------
        Rectangle {
            id: well
            x: Theme.columnWidth + Theme.px(12)
            y: panel.headerHeight - Theme.px(24)
            width: panel.width - x
            height: panel.height - y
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
            TextInput {
                id: query
                anchors { left: searchCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: searchCaption.y + searchCaption.height
                color: Theme.coral
                font.family: Theme.fontFamily
                font.pixelSize: Theme.font(40)
                font.capitalization: Font.AllUppercase
                cursorDelegate: Rectangle { width: Theme.px(3); color: Theme.coral }
                selectByMouse: true
                onTextChanged: root.select(0)

                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape: root.close(); break
                    case Qt.Key_Return:
                    case Qt.Key_Enter: root.launchCurrent(); break
                    case Qt.Key_Down: root.select(list.currentIndex + 1); break
                    case Qt.Key_Up: root.select(list.currentIndex - 1); break
                    case Qt.Key_PageDown: root.select(list.currentIndex + 8); break
                    case Qt.Key_PageUp: root.select(list.currentIndex - 8); break
                    case Qt.Key_Tab: root.cycleGroup(1); break
                    case Qt.Key_Backtab: root.cycleGroup(-1); break
                    default: return
                    }
                    event.accepted = true
                }

                Label {
                    visible: query.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AWAITING INPUT"
                    color: Theme.slate900
                    size: Theme.font(40)
                }
            }
            Rectangle {
                id: underline
                anchors { left: searchCaption.left; right: parent.right; rightMargin: Theme.px(28) }
                y: query.y + query.height + Theme.px(6)
                height: Theme.px(2)
                color: Theme.slate700
            }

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
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Rectangle {
                    id: row
                    required property DesktopEntry modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem

                    width: list.width
                    height: Theme.px(52)
                    color: current ? Theme.slate100 : mouse.containsMouse ? Theme.slate900 : "transparent"
                    border.width: current ? 0 : Theme.borderWidth
                    border.color: Theme.slate700

                    Image {
                        id: icon
                        x: Theme.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.px(32); height: width
                        sourceSize: Qt.size(width, height)
                        source: Apps.iconSource(row.modelData.icon)
                        asynchronous: true
                    }
                    Rectangle {
                        visible: icon.status !== Image.Ready
                        anchors.fill: icon
                        color: "transparent"
                        border.width: Theme.borderWidth
                        border.color: Theme.blue
                    }
                    Label {
                        id: name
                        anchors { left: icon.right; leftMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
                        width: Math.min(implicitWidth, parent.width * 0.45)
                        text: row.modelData.name
                        size: Theme.fontHeadline
                        color: row.current ? Theme.black : Theme.slate300
                        font.weight: row.current ? Font.DemiBold : Font.Medium
                    }
                    Label {
                        anchors {
                            left: name.right; leftMargin: Theme.px(16); right: code.left; rightMargin: Theme.px(16)
                            baseline: name.baseline
                        }
                        text: row.modelData.genericName || row.modelData.comment
                        size: Theme.fontBody
                        color: row.current ? Theme.black : Theme.slate700
                    }
                    Label {
                        id: code
                        anchors { right: parent.right; rightMargin: Theme.px(12); baseline: name.baseline }
                        text: Apps.code(row.modelData)
                        size: Theme.fontLabel
                        color: row.current ? Theme.black : Theme.slate700
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { list.currentIndex = row.index; root.launchCurrent() }
                    }
                }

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
