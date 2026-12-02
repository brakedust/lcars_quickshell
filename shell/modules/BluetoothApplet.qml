import Quickshell
import Quickshell.Bluetooth as Bluez
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

Item {
    id: root

    implicitWidth: Theme.rowHeight
    implicitHeight: Theme.rowHeight

    property bool menuOpen: false
    property bool pairingOpen: false
    property bool triggerHovered: false
    property bool popupHovered: false
    property bool scanTarget: false
    property string feedback: ""
    property bool feedbackError: false
    property var pendingDevice: null
    property string pendingAction: ""

    readonly property var adapter: BluetoothDevices.adapter
    readonly property var pairedDevices: BluetoothDevices.pairedDevices
    readonly property var discoveredDevices: BluetoothDevices.discoveredDevices
    readonly property bool anyConnected: pairedDevices.some(device => device.connected)
    readonly property var budsLinkApp: findApp("budslink")
    readonly property var jamesDspApp: findApp("jamesdsp")

    function normalize(value: string): string {
        return String(value || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    }

    function findApp(needle: string): var {
        return Apps.apps.find(entry => normalize(entry.id).includes(needle)
            || normalize(entry.name).includes(needle)) || null
    }

    function deviceName(device: var): string {
        return device.name || device.deviceName || "UNKNOWN DEVICE"
    }

    function isAirPods(device: var): bool {
        return /airpods/i.test(deviceName(device))
    }

    function audioProfileFor(device: var): string {
        if (!isAirPods(device) || !device.connected)
            return ""

        const deviceNameKey = normalize(deviceName(device))
        for (const node of Pipewire.nodes.values) {
            const properties = node.properties || {}
            const names = [
                node.name, node.description,
                properties["device.name"], properties["device.description"],
                properties["node.name"], properties["node.description"]
            ]
            if (!names.some(name => normalize(name).includes(deviceNameKey)))
                continue

            const profile = properties["api.bluez5.profile"]
                || properties["device.profile.description"]
                || properties["device.profile.name"]
            if (profile)
                return String(profile).replace(/[-_]/g, " ").toUpperCase()
        }
        return ""
    }

    // The device bay sizes from explicit row heights only. Nested layout implicit heights did not
    // shrink the popup after the pairing panel closed, so the buttons stretched to fill the space.
    function listHeight(rows: int): real {
        return rows * Theme.rowHeight + (rows - 1) * Theme.gap
    }

    readonly property real pairedAreaHeight: pairedDevices.length > 0
        ? listHeight(Math.min(pairedDevices.length, 4)) : Theme.rowHeight
    readonly property real discoveredAreaHeight: discoveredDevices.length > 0
        ? listHeight(Math.min(discoveredDevices.length, 3)) : Theme.rowHeight
    readonly property real pairingPanelHeight: pairingOpen
        ? Theme.rowHeight + discoveredAreaHeight + Theme.gap * 3 : 0
    readonly property bool appsVisible: budsLinkApp !== null || jamesDspApp !== null
    readonly property bool feedbackVisible: feedback !== ""
    readonly property int bayItemCount: 3 + (pairingOpen ? 1 : 0) + (appsVisible ? 1 : 0) + (feedbackVisible ? 1 : 0)
    readonly property real bayContentHeight: Theme.rowHeight * (2 + (appsVisible ? 1 : 0) + (feedbackVisible ? 1 : 0))
        + pairedAreaHeight + pairingPanelHeight + Theme.gap * (bayItemCount - 1)

    function openMenu(): void {
        menuOpen = true
        closeTimer.stop()
    }

    function scheduleClose(): void {
        if (!triggerHovered && !popupHovered)
            closeTimer.restart()
    }

    function closePairingPanel(): void {
        pairingOpen = false
        scanTimeout.stop()
        if (adapter && adapter.discovering)
            setScanning(false)
    }

    function closeMenu(): void {
        closeTimer.stop()
        menuOpen = false
        closePairingPanel()
    }

    function setScanning(enabled: bool): void {
        if (!adapter) {
            feedback = "BLUETOOTH ADAPTER UNAVAILABLE"
            feedbackError = true
            return
        }

        scanTarget = enabled
        if (adapter.discovering === enabled) {
            feedback = enabled ? "SCANNING FOR DEVICES" : "DISCOVERY STOPPED"
            feedbackError = false
            return
        }

        feedback = enabled ? "STARTING DISCOVERY" : "STOPPING DISCOVERY"
        feedbackError = false
        scanTimeout.restart()
        BluetoothDevices.setDiscovering(enabled)
    }

    function openPairingPanel(): void {
        pairingOpen = true
        setScanning(true)
    }

    function togglePairingPanel(): void {
        if (pairingOpen)
            closePairingPanel()
        else
            openPairingPanel()
    }

    function requestConnection(device: var): void {
        if (pendingAction !== "")
            return

        pendingDevice = device
        pendingAction = device.connected ? "disconnect" : "connect"
        feedback = (pendingAction === "connect" ? "CONNECTING TO " : "DISCONNECTING FROM ")
            + deviceName(device)
        feedbackError = false
        operationTimeout.restart()
        if (pendingAction === "connect")
            BluetoothDevices.connectDevice(device)
        else
            BluetoothDevices.disconnectDevice(device)
    }

    function requestPairing(device: var): void {
        if (pendingAction !== "")
            return

        pendingDevice = device
        pendingAction = "pair"
        feedback = "PAIRING WITH " + deviceName(device)
        feedbackError = false
        operationTimeout.restart()
        BluetoothDevices.pairDevice(device)
    }

    function deviceStateChanged(): void {
        if (!pendingDevice)
            return

        if (pendingAction === "connect") {
            if (pendingDevice.connected) {
                finishOperation("CONNECTED TO " + deviceName(pendingDevice), false)
            } else if (pendingDevice.state === Bluez.BluetoothDeviceState.Disconnected) {
                finishOperation("CONNECT FAILED — CHECK BLUETOOTH LOG", true)
            }
        } else if (pendingAction === "disconnect") {
            if (!pendingDevice.connected) {
                finishOperation("DISCONNECTED FROM " + deviceName(pendingDevice), false)
            } else if (pendingDevice.state === Bluez.BluetoothDeviceState.Connected) {
                finishOperation("DISCONNECT FAILED — CHECK BLUETOOTH LOG", true)
            }
        }
    }

    function pairingStateChanged(): void {
        if (pendingAction !== "pair" || !pendingDevice)
            return
        if (pendingDevice.paired) {
            finishOperation("PAIRED WITH " + deviceName(pendingDevice), false)
        } else if (!pendingDevice.pairing) {
            pairingSettle.restart()
        }
    }

    function finishOperation(message: string, isError: bool): void {
        operationTimeout.stop()
        pairingSettle.stop()
        pendingAction = ""
        pendingDevice = null
        feedback = message
        feedbackError = isError
    }

    function toggleScan(): void {
        if (adapter)
            setScanning(!adapter.discovering)
        else {
            feedback = "BLUETOOTH ADAPTER UNAVAILABLE"
            feedbackError = true
        }
    }

    HoverHandler {
        id: triggerHover
        onHoveredChanged: {
            root.triggerHovered = hovered
            if (hovered)
                root.openMenu()
            else
                root.scheduleClose()
        }
    }

    Button {
        id: trigger
        anchors.fill: parent
        label: bluetoothIcon.source === "" ? "BT" : ""
        labelSize: Theme.fontItem
        active: root.menuOpen || root.anyConnected || hovered
        activeColor: root.anyConnected ? Theme.blue : Theme.slate100
        normalColor: Theme.slate500
        outlineColor: root.anyConnected ? Theme.blue : Theme.slate700
        normalTextColor: Theme.slate900
        onClicked: {
            if (root.menuOpen)
                root.closeMenu()
            else
                root.openMenu()
        }
    }

    IconImage {
        id: bluetoothIcon
        anchors.centerIn: parent
        width: Theme.px(24)
        height: width
        source: Quickshell.iconPath("bluetooth-symbolic", true)
        visible: source !== ""
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: {
            if (!root.triggerHovered && !root.popupHovered)
                root.closeMenu()
        }
    }

    Timer {
        id: scanTimeout
        interval: 1800
        onTriggered: {
            if (!root.adapter || root.adapter.discovering !== root.scanTarget) {
                root.feedback = root.scanTarget
                    ? "DISCOVERY FAILED — CHECK BLUETOOTH LOG"
                    : "COULD NOT STOP DISCOVERY — CHECK BLUETOOTH LOG"
                root.feedbackError = true
            }
        }
    }

    Timer {
        id: operationTimeout
        interval: 20000
        onTriggered: root.finishOperation(
            root.pendingAction.toUpperCase() + " TIMED OUT — CHECK BLUETOOTH LOG", true)
    }

    Timer {
        id: pairingSettle
        interval: 800
        onTriggered: {
            if (root.pendingAction === "pair" && root.pendingDevice
                    && !root.pendingDevice.paired && !root.pendingDevice.pairing)
                root.finishOperation("PAIRING FAILED — CHECK BLUETOOTH LOG", true)
        }
    }

    Connections {
        target: root.pendingDevice
        function onStateChanged() { root.deviceStateChanged() }
        function onPairedChanged() { root.pairingStateChanged() }
        function onPairingChanged() { root.pairingStateChanged() }
    }

    Connections {
        target: root.adapter
        function onDiscoveringChanged() {
            if (root.adapter && root.adapter.discovering === root.scanTarget) {
                scanTimeout.stop()
                root.feedback = root.scanTarget ? "SCANNING FOR DEVICES" : "DISCOVERY STOPPED"
                root.feedbackError = false
            }
        }
    }

    PopupWindow {
        id: deviceBay
        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.margins.top: Theme.gap
        implicitWidth: Theme.px(360)
        implicitHeight: root.bayContentHeight + Theme.gap * 4
        color: "transparent"
        visible: root.menuOpen
        onClosed: root.closeMenu()

        Item {
            id: surface
            width: deviceBay.width
            height: deviceBay.height

            HoverHandler {
                onHoveredChanged: {
                    root.popupHovered = hovered
                    if (hovered)
                        closeTimer.stop()
                    else
                        root.scheduleClose()
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.black
                opacity: 0.96
                border.width: Theme.borderWidth
                border.color: Theme.blue
                radius: Theme.hairlineRadius
            }

            Hairline {
                anchors.fill: parent
                topCorner: true
                bottomCorner: true
                color: Theme.blue
            }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: Theme.gap * 2
                spacing: Theme.gap

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.rowHeight
                    Label {
                        text: "COMMS / DEVICE BAY"
                        color: Theme.blue
                        size: Theme.fontItem
                        Layout.fillWidth: true
                    }
                    Label {
                        text: root.adapter ? (root.anyConnected ? "LINK ACTIVE" : "STANDBY") : "NO ADAPTER"
                        color: root.adapter ? (root.anyConnected ? Theme.blue : Theme.slate300) : Theme.red
                        size: Theme.fontLabel
                    }
                }

                ListView {
                    id: pairedList
                    Layout.fillWidth: true
                    Layout.preferredHeight: height
                    height: Math.min(root.pairedDevices.length, 4) * Theme.rowHeight
                        + Math.max(0, Math.min(root.pairedDevices.length, 4) - 1) * Theme.gap
                    visible: root.pairedDevices.length > 0
                    clip: true
                    spacing: Theme.gap
                    model: root.pairedDevices
                    delegate: Item {
                        id: pairedRow
                        required property var modelData
                        width: pairedList.width
                        height: Theme.rowHeight
                        readonly property string profile: root.audioProfileFor(modelData)

                        Pill {
                            anchors.fill: parent
                            leftCap: true
                            rightCap: true
                            label: ""
                            color: modelData.connected ? Theme.blueDim
                                : rowMouse.containsMouse ? Theme.slate700 : Theme.slate900
                            border.width: Theme.borderWidth
                            border.color: modelData.connected ? Theme.blue
                                : rowMouse.containsMouse ? Theme.slate300 : Theme.slate700
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.px(22)
                            anchors.rightMargin: Theme.px(22)
                            spacing: Theme.gap

                            Label {
                                text: root.deviceName(pairedRow.modelData)
                                color: pairedRow.modelData.connected ? Theme.blue : Theme.slate300
                                size: Theme.fontLabel
                                Layout.fillWidth: true
                            }
                            Label {
                                visible: root.isAirPods(pairedRow.modelData)
                                    && pairedRow.modelData.batteryAvailable
                                text: visible ? Math.round(pairedRow.modelData.battery * 100) + "%" : ""
                                color: Theme.slate100
                                size: Theme.fontLabel
                            }
                            Label {
                                visible: pairedRow.profile !== ""
                                text: pairedRow.profile
                                color: Theme.slate300
                                size: Theme.fontLabel
                            }
                            Label {
                                text: root.pendingDevice === pairedRow.modelData
                                    ? root.pendingAction.toUpperCase() + "…"
                                    : pairedRow.modelData.connected ? "CONNECTED" : "PAIRED"
                                color: pairedRow.modelData.connected ? Theme.blue : Theme.slate300
                                size: Theme.fontLabel
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            enabled: root.pendingAction === ""
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.requestConnection(pairedRow.modelData)
                        }
                    }
                }

                Label {
                    visible: root.pairedDevices.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.rowHeight
                    text: root.adapter ? "NO PAIRED DEVICES" : "BLUETOOTH ADAPTER UNAVAILABLE"
                    color: root.adapter ? Theme.slate300 : Theme.red
                    size: Theme.fontLabel
                }

                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.rowHeight
                    label: root.pairingOpen ? "CLOSE PAIRING BAY" : "PAIR NEW DEVICE"
                    labelSize: Theme.fontBody
                    outlineColor: Theme.blue
                    normalTextColor: Theme.blue
                    active: root.pairingOpen
                    activeColor: Theme.blue
                    enabled: root.adapter !== null
                    onClicked: root.togglePairingPanel()
                }

                Rectangle {
                    id: pairingPanel
                    visible: root.pairingOpen
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.pairingPanelHeight
                    color: Theme.slate900
                    border.width: Theme.borderWidth
                    border.color: Theme.slate700

                    ColumnLayout {
                        id: pairingContent
                        anchors.fill: parent
                        anchors.margins: Theme.gap
                        spacing: Theme.gap

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.rowHeight
                            Label {
                                text: "PAIRING / DISCOVERY"
                                color: Theme.blue
                                size: Theme.fontLabel
                                Layout.fillWidth: true
                            }
                            Button {
                                label: root.adapter && root.adapter.discovering ? "STOP SCAN" : "SCAN"
                                labelSize: Theme.fontLabel
                                implicitWidth: Theme.px(112)
                                outlineColor: Theme.blue
                                normalTextColor: Theme.blue
                                onClicked: root.toggleScan()
                            }
                        }

                        Label {
                            visible: root.discoveredDevices.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.rowHeight
                            text: root.adapter && root.adapter.discovering
                                ? "SEARCHING FOR DEVICES…" : "NO NEW DEVICES FOUND"
                            color: Theme.slate300
                            size: Theme.fontLabel
                        }

                        ListView {
                            id: discoveredList
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.discoveredAreaHeight
                            height: root.discoveredAreaHeight
                            visible: root.discoveredDevices.length > 0
                            clip: true
                            spacing: Theme.gap
                            model: root.discoveredDevices
                            delegate: Item {
                                id: discoveredRow
                                required property var modelData
                                width: discoveredList.width
                                height: Theme.rowHeight

                                Pill {
                                    anchors.fill: parent
                                    leftCap: true
                                    rightCap: true
                                    label: ""
                                    color: rowMouse.containsMouse ? Theme.slate700 : Theme.slate900
                                    border.width: Theme.borderWidth
                                    border.color: rowMouse.containsMouse ? Theme.slate300 : Theme.slate700
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.px(22)
                                    anchors.rightMargin: Theme.px(22)
                                    Label {
                                        text: root.deviceName(discoveredRow.modelData)
                                        color: Theme.slate300
                                        size: Theme.fontLabel
                                        Layout.fillWidth: true
                                    }
                                    Label {
                                        text: discoveredRow.modelData.pairing ? "PAIRING…" : "PAIR"
                                        color: Theme.blue
                                        size: Theme.fontLabel
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    enabled: root.pendingAction === ""
                                        && !discoveredRow.modelData.pairing
                                    hoverEnabled: true
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.requestPairing(discoveredRow.modelData)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    visible: root.appsVisible
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.rowHeight
                    Button {
                        visible: root.budsLinkApp !== null
                        Layout.fillWidth: true
                        label: "BUDSLINK"
                        labelSize: Theme.fontLabel
                        outlineColor: Theme.coral
                        normalTextColor: Theme.coral
                        onClicked: Apps.launch(root.budsLinkApp)
                    }
                    Button {
                        visible: root.jamesDspApp !== null
                        Layout.fillWidth: true
                        label: "JAMESDSP"
                        labelSize: Theme.fontLabel
                        outlineColor: Theme.coral
                        normalTextColor: Theme.coral
                        onClicked: Apps.launch(root.jamesDspApp)
                    }
                }

                Label {
                    visible: root.feedbackVisible
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.rowHeight
                    text: root.feedback
                    color: root.feedbackError ? Theme.red : Theme.slate300
                    size: Theme.fontLabel
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
