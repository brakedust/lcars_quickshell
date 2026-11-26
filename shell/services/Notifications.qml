pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import QtQuick

// The shell's org.freedesktop.Notifications server.
//
// Without one, the LCARS session has no notification server: D-Bus activation
// falls back to plasma_waitforname, which waits ~60 s for plasmashell — and
// apps that call it synchronously (VS Code via libnotify) freeze meanwhile.
// In the normal Plasma session plasmashell owns the name, so this one simply
// doesn't register there.
//
// Minimal by design (Phase 6 adds history, DND, grouping): plain-text body,
// actions, auto-expiry.
Singleton {
    id: root

    readonly property int defaultTimeout: 6000
    readonly property var list: server.trackedNotifications.values

    // Per-notification bookkeeping, keyed by id. Kept here (not in the popup
    // cards) because cards are recreated whenever the list changes.
    property var meta: ({})

    // ms until a notification expires; 0 = stays until dismissed.
    function timeoutFor(n: Notification): int {
        if (n.urgency === NotificationUrgency.Critical || n.resident) return 0
        return n.expireTimeout > 0 ? n.expireTimeout : defaultTimeout
    }
    function receivedAt(id: int): date {
        return meta[id] ? new Date(meta[id].received) : new Date()
    }
    // Pause expiry while the pointer is over a card; resume with ≥ 2 s left.
    function hold(id: int, on: bool): void {
        const m = meta[id]
        if (!m) return
        m.held = on
        if (!on && m.deadline) m.deadline = Math.max(m.deadline, Date.now() + 2000)
    }

    Timer {
        interval: 500
        repeat: true
        running: root.list.length > 0
        onTriggered: {
            const now = Date.now()
            for (const n of root.list) {
                const m = root.meta[n.id]
                if (m && m.deadline && !m.held && now >= m.deadline) n.expire()
            }
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: false
        persistenceSupported: false
        onNotification: n => {
            n.tracked = true
            const t = root.timeoutFor(n)
            const now = Date.now()
            root.meta[n.id] = { received: now, deadline: t > 0 ? now + t : 0, held: false }
            for (const id in root.meta)        // forget closed notifications
                if (!root.list.some(x => String(x.id) === id) && Number(id) !== n.id) delete root.meta[id]
            console.info("notification:", n.appName, "|", n.summary)
        }
    }
}
