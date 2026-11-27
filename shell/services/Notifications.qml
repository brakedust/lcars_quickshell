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
//
// How it fits together: the NotificationServer below owns the D-Bus name and emits
// one `notification` signal per incoming message. We mark it `tracked` (otherwise
// Quickshell does not keep it), which puts it in `list`; modules/NotificationPopups.qml
// shows one card per list entry. A notification leaves the list when it is
// dismissed (click on the card), closed by its sender, or expired by the timer below.
//
// A singleton: one global instance, reachable from any file importing qs.services
// as `Notifications`. It is created lazily on first use, which is why
// NotificationPopups (the first user) is instantiated in shell.qml.
Singleton {
    id: root

    // Used when the sender gives no expire timeout (ms).
    readonly property int defaultTimeout: 6000
    // Live list of tracked Notification objects, oldest first. `.values` is the plain
    // array of an ObjectModel; being a binding, it updates when the model changes.
    readonly property var list: server.trackedNotifications.values

    // Per-notification bookkeeping, keyed by id. Kept here (not in the popup
    // cards) because cards are recreated whenever the list changes.
    // Entry: { received: <ms since epoch>, deadline: <ms epoch, 0 = never>, held: <bool> }.
    // Mutated in place and deliberately not observed by bindings; only the timer and
    // the handlers below read it.
    property var meta: ({})

    // ms until a notification expires; 0 = stays until dismissed.
    // Critical (urgent) and `resident` notifications never time out on their own.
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

    // One shared 500 ms ticker for all notifications (instead of one timer per card):
    // it runs only while any notification exists, and expires those whose deadline
    // has passed and that are not being hovered. Expiry resolution is therefore 0.5 s.
    // `onTriggered` is the handler for the Timer's `triggered` signal.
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

    // NotificationServer implements org.freedesktop.Notifications. The flags are the
    // capabilities advertised to apps through GetCapabilities; they decide what apps
    // bother to send.
    NotificationServer {
        id: server
        // Notifications survive a live reload of the shell.
        keepOnReload: true
        bodySupported: true
        // Plain text only: no <b>/<a> markup in bodies.
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: false
        // We keep no history yet, so don't advertise persistence.
        persistenceSupported: false
        // `n => { ... }` is a JS arrow function receiving the new Notification.
        onNotification: n => {
            n.tracked = true
            const t = root.timeoutFor(n)
            const now = Date.now()
            root.meta[n.id] = { received: now, deadline: t > 0 ? now + t : 0, held: false }
            // Drop bookkeeping for notifications that are gone. Object keys are
            // strings, hence the String()/Number() conversions when comparing ids.
            for (const id in root.meta)        // forget closed notifications
                if (!root.list.some(x => String(x.id) === id) && Number(id) !== n.id) delete root.meta[id]
            console.info("notification:", n.appName, "|", n.summary)
        }
    }
}
