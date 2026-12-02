pragma Singleton

import Quickshell
import Quickshell.Bluetooth as Bluez
import QtQuick

// Thin adapter over Quickshell's native BlueZ model. UI components consume these
// live device lists and route user actions through the same methods.
Singleton {
    id: root

    readonly property var adapter: Bluez.Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property var devices: adapter ? Array.from(adapter.devices.values) : []
    readonly property var pairedDevices: devices
        .filter(device => device.paired)
        .sort((a, b) => {
            const aAirPods = /airpods/i.test(a.name || a.deviceName || "")
            const bAirPods = /airpods/i.test(b.name || b.deviceName || "")
            return Number(bAirPods) - Number(aAirPods)
                || (a.name || a.deviceName || "").localeCompare(b.name || b.deviceName || "")
        })
    readonly property var discoveredDevices: devices.filter(device => !device.paired)

    function setDiscovering(enabled: bool): void {
        if (!adapter) {
            console.warn("Bluetooth discovery requested without an available adapter")
            return
        }
        adapter.discovering = enabled
    }

    function connectDevice(device: var): void {
        if (!device) {
            console.warn("Bluetooth connect requested without a device")
            return
        }
        device.connect()
    }

    function disconnectDevice(device: var): void {
        if (!device) {
            console.warn("Bluetooth disconnect requested without a device")
            return
        }
        device.disconnect()
    }

    function pairDevice(device: var): void {
        if (!device) {
            console.warn("Bluetooth pairing requested without a device")
            return
        }
        device.pair()
    }

    function cancelPairing(device: var): void {
        if (!device) {
            console.warn("Bluetooth pairing cancellation requested without a device")
            return
        }
        device.cancelPair()
    }
}
