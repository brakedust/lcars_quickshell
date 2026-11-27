pragma Singleton

import Quickshell
import QtQuick

// Shared clock for the whole shell (one timer instead of one per screen).
// Stardate = the real date as YYYY.MM.DD (PLAN.md → Phase 3 decision).
//
// A singleton (one global instance; any file importing qs.services can write
// `Time.time`). All properties are formatted strings ready for a Label, e.g.
//   stardate 2026.11.26 · time 17:23 · seconds 05 · date THU 26 NOV
// Used by the frame's clock/stardate readouts (modules/Frame.qml) and overlay headers.
// Each is a binding on `now`, so every Label showing one repaints by itself when the
// clock ticks. Formats are Qt's QDateTime patterns (yyyy MM dd HH mm ss ddd MMM).
Singleton {
    // SystemClock is Quickshell's wall-clock source; with `precision` Seconds its
    // `date` changes (and the bindings below re-evaluate) once per second, which
    // is the finest resolution anything here shows.
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property date now: clock.date
    readonly property string stardate: Qt.formatDateTime(now, "yyyy.MM.dd")
    readonly property string time: Qt.formatDateTime(now, "HH:mm")
    readonly property string seconds: Qt.formatDateTime(now, "ss")
    readonly property string date: Qt.formatDateTime(now, "ddd dd MMM").toUpperCase()
}
