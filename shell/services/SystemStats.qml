pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Live CPU / memory / power / network figures for the left-column readouts
// (PLAN.md → Phase 4). Everything comes from /proc plus UPower; nothing is
// spawned. Polling runs only while a readout is on screen: consumers bump
// `users` on creation and drop it on destruction.
Singleton {
    id: root

    property int users: 0
    property int intervalMs: 2000

    // CPU
    property real cpu: 0                        // 0..1, busy share since the last sample
    property string load: "—"                   // 1-minute load average

    // Memory
    property real mem: 0                        // 0..1
    property string memDetail: "—"

    // Network (default-route interface)
    property string netType: "OFFLINE"
    property string netIface: ""
    property string netDown: "—"
    property string netUp: "—"

    // GPU (AMD amdgpu via sysfs; empty path = not available)
    property string gpuDir: ""
    property string gpuTempPath: ""
    property real gpu: 0                        // 0..1 busy
    property real gpuTemp: NaN                  // °C (junction)
    property real vramUsed: 0                   // bytes
    property real vramTotal: 0

    // CPU temperature (k10temp / coretemp; empty path = not available)
    property string cpuTempPath: ""
    property string cpuTempName: ""
    property real cpuTemp: NaN                  // °C

    // Root filesystem
    property real disk: 0                       // 0..1
    property string diskDetail: "—"

    // Power
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.isPresent
    // UPowerDevice.percentage is a 0..1 fraction (unverified on this desktop: no battery).
    readonly property real power: hasBattery ? battery.percentage : 1
    readonly property bool discharging: hasBattery && battery.state === UPowerDeviceState.Discharging
    readonly property bool powerAlert: discharging && power <= 0.2
    readonly property string powerValue: hasBattery ? Math.round(power * 100) + "%" : "AC"
    readonly property string powerDetail: {
        if (!hasBattery) return "MAINS · NO BATTERY"
        switch (battery.state) {
        case UPowerDeviceState.Charging: return "AC · CHARGING"
        case UPowerDeviceState.FullyCharged: return "AC · FULL"
        case UPowerDeviceState.Discharging:
            return battery.timeToEmpty > 0 ? "BATT · " + duration(battery.timeToEmpty) : "ON BATTERY"
        default: return UPower.onBattery ? "ON BATTERY" : "AC"
        }
    }

    function duration(seconds: real): string {
        const m = Math.round(seconds / 60)
        return Math.floor(m / 60) + "H " + String(m % 60).padStart(2, "0") + "M"
    }

    function rate(bytesPerSec: real): string {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + " MB/S"
        if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024) + " KB/S"
        return Math.round(bytesPerSec) + " B/S"
    }

    function linkType(iface: string): string {
        if (iface.startsWith("wl")) return "WLAN"
        if (iface.startsWith("en") || iface.startsWith("eth")) return "ETH"
        if (iface.startsWith("tun") || iface.startsWith("wg") || iface.startsWith("tailscale")) return "VPN"
        return iface.toUpperCase().slice(0, 6)
    }

    // ---- sampling ----------------------------------------------------------
    property var _prevCpu: null                 // [busy, total]
    property var _prevNet: null                 // { iface, rx, tx, t }

    component Proc: FileView {
        blockLoading: true
        printErrors: false
    }
    Proc { id: statFile; path: "/proc/stat" }
    Proc { id: loadFile; path: "/proc/loadavg" }
    Proc { id: memFile; path: "/proc/meminfo" }
    Proc { id: netFile; path: "/proc/net/dev" }
    Proc { id: routeFile; path: "/proc/net/route" }

    function sampleCpu(): void {
        statFile.reload()
        const f = statFile.text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number)
        if (f.length < 8) return
        const total = f.reduce((a, b) => a + b, 0)
        const busy = total - f[3] - f[4]          // idle + iowait
        if (_prevCpu && total > _prevCpu[1])
            cpu = (busy - _prevCpu[0]) / (total - _prevCpu[1])
        _prevCpu = [busy, total]

        loadFile.reload()
        load = "LOAD " + (loadFile.text().split(" ")[0] || "—")
    }

    function sampleMem(): void {
        memFile.reload()
        const t = memFile.text()
        const total = Number((t.match(/^MemTotal:\s+(\d+)/m) || [])[1])
        const avail = Number((t.match(/^MemAvailable:\s+(\d+)/m) || [])[1])
        if (!total) return
        mem = (total - avail) / total
        const gb = kb => (kb / 1048576).toFixed(1)
        memDetail = gb(total - avail) + " / " + gb(total) + " GB"
    }

    function defaultIface(): string {
        routeFile.reload()
        let best = "", metric = Infinity
        for (const line of routeFile.text().split("\n").slice(1)) {
            const c = line.trim().split(/\s+/)
            if (c.length < 7 || c[1] !== "00000000" || !(parseInt(c[3], 16) & 2)) continue
            if (Number(c[6]) < metric) { metric = Number(c[6]); best = c[0] }
        }
        return best
    }

    function sampleNet(): void {
        const iface = defaultIface()
        if (iface === "") {
            netType = "OFFLINE"; netIface = ""; netDown = "—"; netUp = "—"
            _prevNet = null
            return
        }
        netFile.reload()
        const line = netFile.text().split("\n").find(l => l.trim().startsWith(iface + ":"))
        if (!line) return
        const c = line.split(":")[1].trim().split(/\s+/).map(Number)
        const now = Date.now()
        if (_prevNet && _prevNet.iface === iface && now > _prevNet.t) {
            const dt = (now - _prevNet.t) / 1000
            netDown = rate(Math.max(0, c[0] - _prevNet.rx) / dt)
            netUp = rate(Math.max(0, c[8] - _prevNet.tx) / dt)
        } else {
            netDown = "—"; netUp = "—"
        }
        netType = linkType(iface)
        netIface = iface
        _prevNet = { iface: iface, rx: c[0], tx: c[8], t: now }
    }

    function readNumber(file: var): real {
        file.reload()
        return Number(file.text().trim())
    }

    function sampleSensors(): void {
        if (cpuTempPath !== "") cpuTemp = readNumber(cpuTempFile) / 1000
        if (gpuDir === "") return
        gpu = readNumber(gpuBusyFile) / 100
        vramUsed = readNumber(vramUsedFile)
        vramTotal = readNumber(vramTotalFile)
        if (gpuTempPath !== "") gpuTemp = readNumber(gpuTempFile) / 1000
    }

    function sample(): void {
        sampleCpu()
        sampleMem()
        sampleNet()
        sampleSensors()
    }

    // ---- sensor discovery (once) --------------------------------------------
    // hwmon numbers and DRM card numbers change between boots, so find the
    // files by driver / label instead of hard-coding paths.
    Proc { id: cpuTempFile; path: root.cpuTempPath }
    Proc { id: gpuBusyFile; path: root.gpuDir ? root.gpuDir + "/gpu_busy_percent" : "" }
    Proc { id: vramUsedFile; path: root.gpuDir ? root.gpuDir + "/mem_info_vram_used" : "" }
    Proc { id: vramTotalFile; path: root.gpuDir ? root.gpuDir + "/mem_info_vram_total" : "" }
    Proc { id: gpuTempFile; path: root.gpuTempPath }

    Process {
        running: true
        command: ["sh", "-c", `
            for d in /sys/class/drm/card?/device; do
                [ -r "$d/gpu_busy_percent" ] || continue
                echo "gpu=$d"
                for l in "$d"/hwmon/hwmon*/temp*_label; do
                    [ "$(cat "$l")" = junction ] && echo "gputemp=\${l%_label}_input"
                done
                break
            done
            for h in /sys/class/hwmon/hwmon*; do
                case "$(cat "$h/name")" in k10temp|coretemp|zenpower) ;; *) continue ;; esac
                for l in "$h"/temp*_label; do
                    case "$(cat "$l")" in Tctl|Tdie|"Package id 0")
                        echo "cputemp=\${l%_label}_input"; echo "cputempname=$(cat "$l")"; break 2 ;;
                    esac
                done
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i < 0) continue
                    const v = line.slice(i + 1)
                    switch (line.slice(0, i)) {
                    case "gpu": root.gpuDir = v; break
                    case "gputemp": root.gpuTempPath = v; break
                    case "cputemp": root.cpuTempPath = v; break
                    case "cputempname": root.cpuTempName = v; break
                    }
                }
                root.sampleSensors()
            }
        }
    }

    // Disk usage has no /proc file (it needs statvfs), so ask df, slowly.
    Process {
        id: dfProc
        command: ["df", "-P", "-B1", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const c = (text.split("\n")[1] || "").trim().split(/\s+/)
                const size = Number(c[1]), used = Number(c[2])
                if (!size) return
                root.disk = used / size
                const gb = b => b >= 99.5 * 1073741824 ? Math.round(b / 1073741824) : (b / 1073741824).toFixed(1)
                root.diskDetail = gb(used) + " / " + gb(size) + " GB"
            }
        }
    }
    Timer {
        interval: 30000
        repeat: true
        running: root.users > 0
        triggeredOnStart: true
        onTriggered: dfProc.running = true
    }

    Timer {
        interval: root.intervalMs
        repeat: true
        running: root.users > 0
        triggeredOnStart: true
        onTriggered: root.sample()
        // Rates need a fresh baseline after a pause.
        onRunningChanged: if (!running) { root._prevCpu = null; root._prevNet = null }
    }
}
