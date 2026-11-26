pragma Singleton

import Quickshell
import QtQuick

// Shared clock for the whole shell (one timer instead of one per screen).
// Stardate = the real date as YYYY.MM.DD (PLAN.md → Phase 3 decision).
Singleton {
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
