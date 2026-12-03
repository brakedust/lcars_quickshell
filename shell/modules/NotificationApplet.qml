import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

IconApplet {
    id: root

    icon: Component {
        NotificationGlyph {
            color: root.hovered ? Theme.slate100 : Theme.slate900
        }
    }
    normalColor: Theme.slate500
    activeColor: Theme.slate100
    outlineColor: Notifications.doNotDisturb ? Theme.coral : Theme.blue
    panelWidth: Theme.px(460)
    panelHeight: Theme.px(520)
    grabFocus: opened
    readonly property bool pillStyle: Config.notificationStyle === "pill"

    property string query: ""
    property string appFilter: ""
    property int urgencyFilter: -1
    property int copyTargetId: -1
    property string copyMessage: ""

    readonly property var appOptions: {
        const options = [""]
        for (const entry of Notifications.history) {
            const appName = entry.appName || "SYSTEM"
            if (options.indexOf(appName) === -1)
                options.push(appName)
        }
        return options
    }
    readonly property string effectiveAppFilter:
        appOptions.indexOf(appFilter) >= 0 ? appFilter : ""
    readonly property string appFilterLabel:
        effectiveAppFilter === "" ? "ALL APPS" : effectiveAppFilter
    readonly property string urgencyFilterLabel: urgencyLabel(urgencyFilter)
    readonly property var filteredHistory: {
        const needle = query.trim().toLowerCase()
        return Notifications.history.filter(entry => {
            const appName = entry.appName || "SYSTEM"
            const text = [appName, entry.summary || "", entry.body || ""].join(" ").toLowerCase()
            return (!needle || text.indexOf(needle) >= 0)
                && (!effectiveAppFilter || appName === effectiveAppFilter)
                && (urgencyFilter < 0 || entry.urgency === urgencyFilter)
        })
    }

    function cycleAppFilter(): void {
        let index = appOptions.indexOf(effectiveAppFilter)
        if (index < 0)
            index = 0
        appFilter = appOptions[(index + 1) % appOptions.length]
    }

    function urgencyLabel(urgency: int): string {
        if (urgency === NotificationUrgency.Low) return "LOW URGENCY"
        if (urgency === NotificationUrgency.Normal) return "NORMAL URGENCY"
        if (urgency === NotificationUrgency.Critical) return "CRITICAL URGENCY"
        return "ALL URGENCY"
    }

    function cycleUrgencyFilter(): void {
        const options = [
            -1,
            NotificationUrgency.Low,
            NotificationUrgency.Normal,
            NotificationUrgency.Critical
        ]
        let index = options.indexOf(urgencyFilter)
        if (index < 0)
            index = 0
        urgencyFilter = options[(index + 1) % options.length]
    }

    function copyNotification(entry: var): void {
        const content = [entry.appName, entry.summary, entry.body]
            .filter(part => typeof part === "string" && part.trim() !== "")
            .join("\n\n")
        if (content === "") {
            copyTargetId = entry.id
            copyMessage = "NO TEXT"
            copyStatusTimer.restart()
            return
        }

        Quickshell.clipboardText = content
        copyTargetId = entry.id
        copyMessage = "COPIED"
        copyStatusTimer.restart()
    }

    Timer {
        id: copyStatusTimer
        interval: 2000
        onTriggered: root.copyMessage = ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.gap * 2
        spacing: Theme.gap

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowHeight

            Label {
                Layout.fillWidth: true
                text: "NOTIFICATION LOG"
                color: Theme.blue
                size: Theme.fontItem
            }
            Label {
                text: Notifications.history.length + " / " + Notifications.historyLimit
                color: Theme.slate500
                size: Theme.fontLabel
            }
            Button {
                label: Notifications.doNotDisturb ? "DND ON" : "DND OFF"
                labelSize: Theme.fontLabel
                active: Notifications.doNotDisturb
                activeColor: Theme.coral
                outlineColor: Theme.coral
                normalTextColor: Theme.coral
                onClicked: Notifications.setDoNotDisturb(!Notifications.doNotDisturb)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowHeight
            color: Theme.black
            border.width: Theme.borderWidth
            border.color: Theme.slate700

            Label {
                anchors.fill: parent
                anchors.leftMargin: Theme.labelPadding
                text: "SEARCH APP, TITLE, OR MESSAGE"
                color: Theme.slate500
                size: Theme.fontBody
                visible: root.query === ""
            }

            TextInput {
                id: searchField
                anchors.fill: parent
                anchors.leftMargin: Theme.labelPadding
                anchors.rightMargin: Theme.labelPadding
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.slate100
                selectionColor: Theme.blueDim
                selectedTextColor: Theme.white
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                font.capitalization: Font.AllUppercase
                activeFocusOnPress: true
                text: root.query
                onTextEdited: root.query = text
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowHeight

            Button {
                Layout.fillWidth: true
                label: root.appFilterLabel
                labelSize: Theme.fontLabel
                outlineColor: Theme.blue
                onClicked: root.cycleAppFilter()
            }
            Button {
                Layout.fillWidth: true
                label: root.urgencyFilterLabel
                labelSize: Theme.fontLabel
                outlineColor: Theme.blue
                onClicked: root.cycleUrgencyFilter()
            }
            Button {
                implicitWidth: Theme.px(100)
                label: "CLEAR"
                labelSize: Theme.fontLabel
                activeColor: Theme.red
                outlineColor: Theme.coral
                normalTextColor: Theme.coral
                enabled: Notifications.history.length > 0 || Notifications.list.length > 0
                onClicked: Notifications.clearAll()
            }
        }

        ListView {
            id: historyList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Theme.gap
            model: root.filteredHistory

            header: Label {
                width: historyList.width
                height: root.filteredHistory.length === 0 ? Theme.rowHeight : 0
                visible: root.filteredHistory.length === 0
                text: Notifications.history.length === 0
                    ? "NO NOTIFICATIONS" : "NO MATCHING NOTIFICATIONS"
                color: Theme.slate500
                size: Theme.fontLabel
            }

            delegate: Item {
                id: historyEntry
                required property var modelData
                width: historyList.width
                height: cardContent.implicitHeight + Theme.gap * 2
                readonly property bool critical:
                    modelData.urgency === NotificationUrgency.Critical
                readonly property var liveNotification:
                    Notifications.liveNotification(modelData.id)

                Rectangle {
                    anchors.fill: parent
                    color: Theme.black
                    radius: Theme.hairlineRadius
                }
                Hairline {
                    anchors.fill: parent
                    topCorner: true
                    bottomCorner: true
                    color: historyEntry.critical ? Theme.red
                        : root.pillStyle ? Theme.blue : Theme.slate500
                }

                ColumnLayout {
                    id: cardContent
                    anchors.fill: parent
                    anchors.margins: Theme.gap * 2
                    spacing: Theme.px(4)

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.rowHeight

                        Pill {
                            Layout.preferredWidth: Theme.px(190)
                            Layout.preferredHeight: Theme.rowHeight
                            visible: root.pillStyle
                            leftCap: true
                            rightCap: true
                            label: historyEntry.modelData.appName || "SYSTEM"
                            labelSize: Theme.fontLabel
                            labelColor: Theme.black
                            color: historyEntry.critical ? Theme.red : Theme.blue
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: !root.pillStyle
                            text: historyEntry.modelData.appName || "SYSTEM"
                            color: historyEntry.critical ? Theme.red : Theme.slate300
                            size: Theme.fontLabel
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: Qt.formatDateTime(new Date(historyEntry.modelData.received), "HH:mm:ss")
                            color: Theme.slate500
                            size: Theme.fontMicro
                            horizontalAlignment: Text.AlignRight
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        text: historyEntry.modelData.summary || ""
                        color: historyEntry.critical ? Theme.red
                            : root.pillStyle ? Theme.coral : Theme.slate100
                        size: Theme.fontBody
                        wrapMode: Text.Wrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: historyEntry.modelData.body || ""
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: Theme.slate300
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontBody
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Button {
                            implicitWidth: Theme.px(100)
                            label: root.copyTargetId === historyEntry.modelData.id
                                && root.copyMessage !== "" ? root.copyMessage : "COPY"
                            labelSize: Theme.fontLabel
                            outlineColor: Theme.blue
                            onClicked: root.copyNotification(historyEntry.modelData)
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: historyEntry.liveNotification
                                ? historyEntry.liveNotification.actions : []
                            delegate: Button {
                                required property NotificationAction modelData
                                label: modelData.text || "OPEN"
                                labelSize: Theme.fontLabel
                                implicitWidth: Theme.px(110)
                                onClicked: modelData.invoke()
                            }
                        }
                    }
                }
            }
        }
    }
}
