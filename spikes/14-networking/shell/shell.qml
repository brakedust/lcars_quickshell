// S14: Quickshell.Networking (NetworkManager) + /proc/net/dev throughput.
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick

ShellRoot {
    property var lastBytes: ({})

    Timer {
        interval: 3000; running: true
        onTriggered: {
            console.info("S14 backend:", Networking.backend, "| wifiEnabled:", Networking.wifiEnabled)
            console.info("S14 devices obj:", Networking.devices, "| values:", Networking.devices.values, "| count:", Networking.devices.values ? Networking.devices.values.length : "n/a")
            const devs = Networking.devices.values
            for (let i = 0; i < devs.length; i++) {
                const d = devs[i]
                console.info("S14 device", d.name, "| type", DeviceType.toString(d.type),
                             "| state", DeviceConnectionState.toString(d.state), "| connected", d.connected,
                             "| address", d.address)
            }
        }
    }

    // Throughput: sample /proc/net/dev twice, 1 s apart.
    FileView { id: netdev; path: "/proc/net/dev" }
    Timer {
        id: sampler; interval: 1000; repeat: true; running: true
        property int n: 0
        onTriggered: {
            netdev.reload()
            const now = {}
            netdev.text().split("\n").slice(2).forEach(line => {
                const m = line.trim().split(/[:\s]+/)
                if (m.length > 9 && m[0] !== "lo") now[m[0]] = { rx: Number(m[1]), tx: Number(m[9]) }
            })
            if (n > 0) for (const k in now) if (lastBytes[k]) {
                const rx = now[k].rx - lastBytes[k].rx, tx = now[k].tx - lastBytes[k].tx
                if (rx || tx) console.info("S14 rate", k, "DN", (rx/1024).toFixed(1), "KiB/s | UP", (tx/1024).toFixed(1), "KiB/s")
            }
            lastBytes = now
            if (++n > 3) running = false
        }
    }
}
