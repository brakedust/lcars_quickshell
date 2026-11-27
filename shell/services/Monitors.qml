pragma Singleton

import Quickshell
import QtQuick

// Registry of the system monitors the left column can show. Each entry's
// figures come from SystemStats; `view(id)` turns them into what a Readout
// displays. The selection lives in the state file (Config.monitorIds).
//
// Singleton: one shared instance, used as `Monitors` from any file importing
// qs.services. Key API:
//   all / offered     every registered monitor / those usable on this machine
//   selected          ids shown in the left column (registry order, at most `max`)
//   toggle(id)        add or remove a monitor and persist it; false if `max` blocks it
//   view(id)          the display values for one monitor, see below
// The left column (modules/LeftColumn.qml) repeats MonitorReadout over `selected`;
// the picker window (modules/MonitorPicker.qml) shows `offered`.
Singleton {
    id: root

    // Cap on simultaneously shown monitors (what fits in the left panel).
    readonly property int max: 5

    // Registry order is also the display order in the left column.
    // (`note` is the one-line description shown in the picker.)
    readonly property var all: [
        { id: "cpu", label: "CPU", note: "Utilisation and load average" },
        { id: "mem", label: "MEM", note: "Memory in use" },
        { id: "pwr", label: "PWR", note: "Battery or mains" },
        { id: "net", label: "NET", note: "Default link and transfer rates" },
        { id: "gpu", label: "GPU", note: "Busy %, junction temperature, VRAM" },
        { id: "cputemp", label: "CPU TEMP", note: "Package temperature" },
        { id: "disk", label: "DISK", note: "Root filesystem usage" }
    ]

    // A monitor is available if its data source exists on this machine. SystemStats
    // leaves the sensor paths empty when its discovery script found nothing.
    function available(id: string): bool {
        switch (id) {
        case "gpu": return SystemStats.gpuDir !== ""
        case "cputemp": return SystemStats.cpuTempPath !== ""
        default: return true
        }
    }

    readonly property var offered: all.filter(m => available(m.id))
    // Valid, available ids in registry order, capped at `max`. Filtering the registry
    // by the saved list (not the other way round) is what discards unknown ids and
    // enforces registry order whatever order the file has.
    readonly property var selected: offered.map(m => m.id).filter(id => Config.monitorIds.includes(id)).slice(0, max)
    readonly property int count: selected.length

    function isSelected(id: string): bool { return selected.includes(id) }

    // Returns false when the cap blocks adding. Both branches save the new list through
    // Config, which rewrites state.json; `selected` then updates by itself (binding).
    function toggle(id: string): bool {
        if (isSelected(id)) {
            Config.setMonitorIds(selected.filter(s => s !== id))
            return true
        }
        if (selected.length >= max) return false
        Config.setMonitorIds(selected.concat([id]))
        return true
    }

    // Formatting helpers: fraction 0..1 -> "42%"; Celsius -> "63°C" ("—" when no reading, NaN).
    function pct(x: real): string { return Math.round(x * 100) + "%" }
    function deg(t: real): string { return isNaN(t) ? "—" : Math.round(t) + "°C" }

    // { label, value, level, alert, detail, lines } for a Readout:
    //   value  the big text (top right)      level   meter fill 0..1; -1 hides the meter
    //   alert  turns the readout red         detail  small dim line (bottom right)
    //   lines  extra text rows under the title (NET's DN/UP rates)
    // Reads SystemStats properties, so a binding on view(id) stays live: QML records
    // every property read while evaluating a binding, even inside called functions,
    // and re-runs the whole expression when any of them changes (MonitorReadout does
    // `readonly property var v: Monitors.view(monitorId)`).
    // Alert thresholds: >= 90 % busy/used (CPU, MEM, GPU, DISK), GPU >= 90 °C, CPU >= 85 °C;
    // PWR's comes from SystemStats (discharging at <= 20 %).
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
            // bytes -> binary GB (1073741824 = 2^30), one decimal
            const gb = b => (b / 1073741824).toFixed(1)
            return { label: "GPU", value: pct(S.gpu), level: S.gpu, alert: S.gpu >= 0.9 || S.gpuTemp >= 90,
                     detail: (isNaN(S.gpuTemp) ? "" : deg(S.gpuTemp) + " · ") + gb(S.vramUsed) + "/" + gb(S.vramTotal) + " GB", lines: [] }
        }
        case "cputemp":
            // The meter spans 0..100 °C, clamped to 0..1.
            return { label: "CPU TEMP", value: deg(S.cpuTemp), level: Math.max(0, Math.min(1, S.cpuTemp / 100)),
                     alert: S.cpuTemp >= 85, detail: S.cpuTempName, lines: [] }
        case "disk":
            return { label: "DISK", value: pct(S.disk), level: S.disk, alert: S.disk >= 0.9, detail: S.diskDetail, lines: [] }
        }
        // Unknown id: an inert placeholder rather than an error.
        return { label: id.toUpperCase(), value: "—", level: -1, alert: false, detail: "", lines: [] }
    }
}
