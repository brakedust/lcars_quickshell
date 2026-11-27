pragma Singleton

import Quickshell
import QtQuick

// Registry of the system monitors the left column can show. Each entry's
// figures come from SystemStats; `view(id)` turns them into what a Readout
// displays. The selection lives in the state file (Config.monitorIds).
Singleton {
    id: root

    readonly property int max: 5

    // Registry order is also the display order in the left column.
    readonly property var all: [
        { id: "cpu", label: "CPU", note: "Utilisation and load average" },
        { id: "mem", label: "MEM", note: "Memory in use" },
        { id: "pwr", label: "PWR", note: "Battery or mains" },
        { id: "net", label: "NET", note: "Default link and transfer rates" },
        { id: "gpu", label: "GPU", note: "Busy %, junction temperature, VRAM" },
        { id: "cputemp", label: "CPU TEMP", note: "Package temperature" },
        { id: "disk", label: "DISK", note: "Root filesystem usage" }
    ]

    function available(id: string): bool {
        switch (id) {
        case "gpu": return SystemStats.gpuDir !== ""
        case "cputemp": return SystemStats.cpuTempPath !== ""
        default: return true
        }
    }

    readonly property var offered: all.filter(m => available(m.id))
    // Valid, available ids in registry order, capped at `max`.
    readonly property var selected: offered.map(m => m.id).filter(id => Config.monitorIds.includes(id)).slice(0, max)
    readonly property int count: selected.length

    function isSelected(id: string): bool { return selected.includes(id) }

    // Returns false when the cap blocks adding.
    function toggle(id: string): bool {
        if (isSelected(id)) {
            Config.setMonitorIds(selected.filter(s => s !== id))
            return true
        }
        if (selected.length >= max) return false
        Config.setMonitorIds(selected.concat([id]))
        return true
    }

    function pct(x: real): string { return Math.round(x * 100) + "%" }
    function deg(t: real): string { return isNaN(t) ? "—" : Math.round(t) + "°C" }

    // { label, value, level, alert, detail, lines } for a Readout. Reads
    // SystemStats properties, so a binding on view(id) stays live.
    function view(id: string): var {
        const S = SystemStats
        switch (id) {
        case "cpu":
            return { label: "CPU", value: pct(S.cpu), level: S.cpu, alert: S.cpu >= 0.9, detail: S.load, lines: [] }
        case "mem":
            return { label: "MEM", value: pct(S.mem), level: S.mem, alert: S.mem >= 0.9, detail: S.memDetail, lines: [] }
        case "pwr":
            return { label: "PWR", value: S.powerValue, level: S.power, alert: S.powerAlert, detail: S.powerDetail, lines: [] }
        case "net":
            return { label: "NET", value: S.netType, level: -1, alert: false, detail: S.netIface,
                     lines: ["DN " + S.netDown, "UP " + S.netUp] }
        case "gpu": {
            const gb = b => (b / 1073741824).toFixed(1)
            return { label: "GPU", value: pct(S.gpu), level: S.gpu, alert: S.gpu >= 0.9 || S.gpuTemp >= 90,
                     detail: (isNaN(S.gpuTemp) ? "" : deg(S.gpuTemp) + " · ") + gb(S.vramUsed) + "/" + gb(S.vramTotal) + " GB", lines: [] }
        }
        case "cputemp":
            return { label: "CPU TEMP", value: deg(S.cpuTemp), level: Math.max(0, Math.min(1, S.cpuTemp / 100)),
                     alert: S.cpuTemp >= 85, detail: S.cpuTempName, lines: [] }
        case "disk":
            return { label: "DISK", value: pct(S.disk), level: S.disk, alert: S.disk >= 0.9, detail: S.diskDetail, lines: [] }
        }
        return { label: id.toUpperCase(), value: "—", level: -1, alert: false, detail: "", lines: [] }
    }
}
