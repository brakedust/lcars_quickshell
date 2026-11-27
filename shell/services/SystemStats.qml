pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Live system figures for the left-column monitors (PLAN.md → Phase 4): CPU, memory,
// power, network, GPU, CPU temperature and root-disk usage.
//
// Singleton (one global instance, used as `SystemStats`). It only produces raw numbers
// and ready-made strings; services/Monitors.qml turns them into what a Readout shows.
//
// Where the data comes from:
//   * CPU, memory, load, network: the kernel's /proc text files, read in-process with
//     FileView (no child processes);
//   * power: UPower over D-Bus, through Quickshell's UPower service;
//   * GPU and temperatures: sysfs files whose paths are found once at startup by a
//     small shell script (see "sensor discovery" below);
//   * disk: `df` every 30 s (needs statvfs, which has no /proc file).
//
// Polling is demand driven: consumers (LeftColumn while its panel is visible, the
// MonitorPicker window) do `SystemStats.users++` when they appear and `users--` when
// they go away. The 2 s sampling timer runs only while users > 0, so nothing is read
// in Rails/Hidden mode. All monitors are sampled whether or not they're selected
// (the picker shows them all); that is a handful of tiny file reads every 2 s.
Singleton {
    id: root

    // Number of visible consumers (a reference count); see above.
    property int users: 0
    property int intervalMs: 2000

    // Results. These are plain properties assigned by the sample*() functions, so
    // anything bound to them (via Monitors.view) updates on every sample.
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
    // gpuDir / gpuTempPath are filled by the discovery script; Monitors.available()
    // hides the GPU monitor while gpuDir is empty.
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
    // UPower.displayDevice is UPower's composite "display" device (the whole battery
    // as one thing); null or not present on a desktop without a battery.
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.isPresent
    // UPowerDevice.percentage is a 0..1 fraction (unverified on this desktop: no battery).
    // Without a battery we pretend a full meter and show "AC".
    readonly property real power: hasBattery ? battery.percentage : 1
    readonly property bool discharging: hasBattery && battery.state === UPowerDeviceState.Discharging
    readonly property bool powerAlert: discharging && power <= 0.2
    readonly property string powerValue: hasBattery ? Math.round(power * 100) + "%" : "AC"
    // A multi-line `{ ... }` binding is a function body whose `return` gives the value;
    // it is re-run when `battery.state`, `timeToEmpty` etc. change.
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

    // Seconds -> "2H 10M" (minutes zero-padded).
    function duration(seconds: real): string {
        const m = Math.round(seconds / 60)
        return Math.floor(m / 60) + "H " + String(m % 60).padStart(2, "0") + "M"
    }

    // Bytes per second -> "B/S", "KB/S" or "MB/S" (binary units: 1024), picking the unit by size.
    function rate(bytesPerSec: real): string {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576).toFixed(1) + " MB/S"
        if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024) + " KB/S"
        return Math.round(bytesPerSec) + " B/S"
    }

    // Short link label from the Linux interface name prefix (wlp3s0, enp5s0, eth0,
    // tun0, wg0, tailscale0 ...); anything else shows its own name, at most 6 letters.
    function linkType(iface: string): string {
        if (iface.startsWith("wl")) return "WLAN"
        if (iface.startsWith("en") || iface.startsWith("eth")) return "ETH"
        if (iface.startsWith("tun") || iface.startsWith("wg") || iface.startsWith("tailscale")) return "VPN"
        return iface.toUpperCase().slice(0, 6)
    }

    // ---- sampling ----------------------------------------------------------
    // The kernel exposes CPU time and network bytes as ever-growing counters, so a
    // rate needs two samples: these hold the previous one (leading "_" = private by
    // convention). null means "no baseline yet", so the first sample shows 0 % / "—".
    property var _prevCpu: null                 // [busy, total]
    property var _prevNet: null                 // { iface, rx, tx, t }

    // `component Name: BaseType { ... }` declares an inline component, a reusable type
    // private to this file. Each Proc is a FileView; with blockLoading, text() returns
    // the file contents synchronously (fine for tiny /proc and sysfs files). These
    // files report a size of 0 and change constantly, so every sample calls reload()
    // first to re-read them; errors are silenced.
    component Proc: FileView {
        blockLoading: true
        printErrors: false
    }
    Proc { id: statFile; path: "/proc/stat" }
    Proc { id: loadFile; path: "/proc/loadavg" }
    Proc { id: memFile; path: "/proc/meminfo" }
    Proc { id: netFile; path: "/proc/net/dev" }
    Proc { id: routeFile; path: "/proc/net/route" }

    // CPU utilisation. The first line of /proc/stat is the all-CPU total, in jiffies
    // (cumulative time since boot):
    //   cpu  user nice system idle iowait irq softirq steal guest guest_nice
    // slice(1, 9) drops the "cpu" word and keeps the first 8 numbers (user..steal;
    // guest time is already counted inside user). total = their sum; idle time is
    // f[3] (idle) + f[4] (iowait), so busy = total - idle - iowait. The utilisation is
    // the busy share of the time that passed since the previous sample (a delta).
    function sampleCpu(): void {
        statFile.reload()
        const f = statFile.text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number)
        if (f.length < 8) return
        const total = f.reduce((a, b) => a + b, 0)
        const busy = total - f[3] - f[4]          // idle + iowait
        if (_prevCpu && total > _prevCpu[1])
            cpu = (busy - _prevCpu[0]) / (total - _prevCpu[1])
        _prevCpu = [busy, total]

        // /proc/loadavg starts with the 1-, 5- and 15-minute load averages.
        loadFile.reload()
        load = "LOAD " + (loadFile.text().split(" ")[0] || "—")
    }

    // Memory in use = MemTotal - MemAvailable (the kernel's estimate of what can be
    // used without swapping; includes reclaimable cache), both in kB, from lines like
    // "MemTotal:       32768000 kB". The regex is multi-line (/m: ^ matches at each
    // line start); `(match || [])[1]` is the captured digits, or undefined when the
    // line is missing, which becomes NaN and makes `!total` skip the update.
    // 1048576 kB = 1 GiB.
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

    // Name of the interface that carries the default route ("" = offline).
    // /proc/net/route is a whitespace-separated table (first line = header):
    //   Iface Destination Gateway Flags RefCnt Use Metric Mask MTU Window IRTT
    // Addresses and flags are hex. A default route has Destination 00000000, and we
    // want the ones with the gateway flag (0x2) set; with several, the lowest Metric
    // (c[6]) wins, which is what the kernel itself prefers. That skips e.g. a
    // docker bridge, which has no default route.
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

    // Transfer rates of the default interface. /proc/net/dev has one line per
    // interface: "  eth0: <rx bytes> <rx packets> ... (8 receive fields) <tx bytes> ...".
    // After the colon, field 0 is total bytes received and field 8 total bytes sent;
    // like CPU time these only grow, so the rate is the byte delta divided by the elapsed
    // seconds since the previous sample. The baseline is discarded when the interface
    // changes or goes away (a delta between two different interfaces is meaningless);
    // Math.max(0, ...) guards against a counter reset.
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

    // Reads a one-number sysfs file (e.g. a temperature in millidegrees).
    function readNumber(file: var): real {
        file.reload()
        return Number(file.text().trim())
    }

    // The sysfs units differ: hwmon temperatures are millidegrees Celsius (/ 1000),
    // gpu_busy_percent is 0..100 (/ 100 for a fraction), VRAM figures are bytes.
    // The *File objects point at paths that stay empty until discovery below has run
    // (an empty path makes the FileView inert), hence the guards.
    function sampleSensors(): void {
        if (cpuTempPath !== "") cpuTemp = readNumber(cpuTempFile) / 1000
        if (gpuDir === "") return
        gpu = readNumber(gpuBusyFile) / 100
        vramUsed = readNumber(vramUsedFile)
        vramTotal = readNumber(vramTotalFile)
        if (gpuTempPath !== "") gpuTemp = readNumber(gpuTempFile) / 1000
    }

    // One tick of the sampling timer (every `intervalMs` while `users > 0`).
    function sample(): void {
        sampleCpu()
        sampleMem()
        sampleNet()
        sampleSensors()
    }

    // ---- sensor discovery (once) --------------------------------------------
    // hwmon numbers and DRM card numbers change between boots, so find the
    // files by driver / label instead of hard-coding paths.
    // These FileViews read the discovered files; their `path` bindings update once
    // the discovery script below has set gpuDir / gpuTempPath / cpuTempPath.
    Proc { id: cpuTempFile; path: root.cpuTempPath }
    Proc { id: gpuBusyFile; path: root.gpuDir ? root.gpuDir + "/gpu_busy_percent" : "" }
    Proc { id: vramUsedFile; path: root.gpuDir ? root.gpuDir + "/mem_info_vram_used" : "" }
    Proc { id: vramTotalFile; path: root.gpuDir ? root.gpuDir + "/mem_info_vram_total" : "" }
    Proc { id: gpuTempFile; path: root.gpuTempPath }

    // Discovery script, run once at startup. A Process spawns an external command;
    // `running: true` starts it as soon as the object is created. Here it is `sh -c`
    // with the script, which prints `key=value` lines that the StdioCollector parses
    // below. (Comments can't go inside the script: it is a template literal, i.e. a
    // backtick string, and they would become part of the script. `\${...}` is an
    // escaped `${`, so QML passes the shell its own ${...} syntax instead of
    // interpolating.) What it does:
    //
    //  1. GPU: for each /sys/class/drm/card?/device, skip devices without a readable
    //     gpu_busy_percent file (provided by the amdgpu driver, so Intel/NVIDIA
    //     cards are skipped and the GPU monitor stays unavailable). For the first
    //     match print `gpu=<device dir>`, then look through that device's
    //     hwmon/hwmon*/temp*_label files for one whose label is "junction" (the AMD
    //     hot-spot temperature) and print `gputemp=<...>/tempN_input`: the label file is
    //     tempN_label, and `\${l%_label}_input` strips the "_label" suffix and appends
    //     "_input", which is the file holding the actual reading. Then `break` (one GPU).
    //  2. CPU temperature: for each /sys/class/hwmon/hwmon*, read its `name`. Only the
    //     CPU drivers k10temp (AMD), coretemp (Intel) and zenpower are of interest;
    //     `continue` skips every other chip. In the chosen chip, look through the
    //     temp*_label files for the package-level sensor: "Tctl" or "Tdie" (AMD) or
    //     "Package id 0" (Intel). Print `cputemp=<...>/tempN_input` and
    //     `cputempname=<the label>` (shown as the detail line), then `break 2`
    //     leaves both loops: the first match wins.
    //
    // If a glob matches nothing the shell passes the pattern through literally, `cat`
    // fails, the comparison is false and nothing is printed, so a machine without
    // these sensors just yields no lines (and the monitors are not offered).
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
        // StdioCollector buffers the process's whole stdout; onStreamFinished fires
        // once it ends, with the text in `text`. Parse each `key=value` line (split at
        // the first "=") and store the path in the matching property, which makes the
        // *File objects above start pointing at real files and the monitors available.
        // Then sample the sensors straight away instead of waiting for the next tick.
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

    // Disk usage has no /proc file (it needs statvfs), so ask df, slowly (30 s timer below).
    // `-P` = stable POSIX output format, `-B1` = sizes in bytes. The output is a header
    // line plus one line: "<fs> <1-blocks> <used> <available> <use%> <mount>", so
    // columns 1 and 2 of line 1 are the size and the used bytes. The bar is used/size,
    // which can differ slightly from df's own Use% (that one leaves out reserved
    // space). The label shows whole GB from 99.5 GB up (to keep it short), else one
    // decimal; 1073741824 = 2^30 (binary GB).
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
    // A Timer fires `triggered` every `interval` ms while `running`. `running` is bound
    // to `users > 0`, so it starts and stops by itself; triggeredOnStart also fires
    // once immediately when it starts. Here it launches df by setting `running` on the
    // Process above.
    Timer {
        interval: 30000
        repeat: true
        running: root.users > 0
        triggeredOnStart: true
        onTriggered: dfProc.running = true
    }

    // The main sampling timer.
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
