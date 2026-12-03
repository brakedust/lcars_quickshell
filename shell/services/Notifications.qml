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
// Text-only by design: image notifications, markup, and grouping remain deferred.
// Notifications have session history, DND, actions, and auto-expiry.
//
// How it fits together: the NotificationServer below owns the D-Bus name and emits
// one `notification` signal per incoming message. We mark it `tracked` (otherwise
// Quickshell does not keep it), which puts it in `list`; modules/NotificationPopups.qml
// shows one card per list entry. A notification leaves the list when it is
// dismissed (click on a card), closed by its sender, or expired by the timer below.
// Their display snapshots remain in the bounded session history.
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
    readonly property int historyLimit: 50
    // These values survive a QML soft reload but are discarded with the shell process.
    readonly property var history: JSON.parse(session.historyJson)
    property alias doNotDisturb: session.doNotDisturb
    readonly property var popupList: doNotDisturb
        ? list.filter(n => n.urgency === NotificationUrgency.Critical)
        : list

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
    function setDoNotDisturb(enabled: bool): void {
        doNotDisturb = enabled
    }

    function clearAll(): void {
        const activeNotifications = root.list.slice()
        for (const notification of activeNotifications)
            notification.dismiss()
        root.storeHistory([])
        root.meta = ({})
    }

    function storeHistory(entries: var): void {
        session.historyJson = JSON.stringify(entries)
    }

    function liveNotification(id: int): var {
        return root.list.find(n => n.id === id) || null
    }

    function syncHistoryActivity(): void {
        let changed = false
        const updated = root.history.map(entry => {
            const active = root.liveNotification(entry.id) !== null
            if (active !== entry.active) {
                changed = true
                return {
                    id: entry.id,
                    appName: entry.appName,
                    summary: entry.summary,
                    body: entry.body,
                    urgency: entry.urgency,
                    received: entry.received,
                    active: active
                }
            }
            return entry
        })
        if (changed)
            root.storeHistory(updated)
    }

    function syncMeta(): void {
        for (const n of root.list) {
            if (root.meta[n.id])
                continue
            const entry = root.history.find(item => item.id === n.id)
            const received = entry ? entry.received : Date.now()
            const timeout = root.timeoutFor(n)
            root.meta[n.id] = {
                received: received,
                deadline: timeout > 0 ? received + timeout : 0,
                held: false
            }
        }
        for (const id in root.meta) {
            if (!root.list.some(n => String(n.id) === id))
                delete root.meta[id]
        }
    }

    onListChanged: {
        syncHistoryActivity()
        syncMeta()
    }
    Component.onCompleted: {
        syncHistoryActivity()
        syncMeta()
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

    PersistentProperties {
        id: session
        reloadableId: "notification-center"
        // JSON text survives QML engine reloads; entries contain snapshots, not live objects.
        property string historyJson: "[]"
        property bool doNotDisturb: false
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
        // History is session-only; do not advertise persistence across restarts.
        persistenceSupported: false
        // `n => { ... }` is a JS arrow function receiving the new Notification.
        onNotification: n => {
            n.tracked = true
            const t = root.timeoutFor(n)
            const now = Date.now()
            root.meta[n.id] = { received: now, deadline: t > 0 ? now + t : 0, held: false }
            const previousIndex = root.history.findIndex(item => item.id === n.id)
            const previous = previousIndex >= 0 ? root.history[previousIndex] : null
            const entry = {
                id: n.id,
                appName: n.appName,
                summary: n.summary,
                body: n.body,
                urgency: n.urgency,
                received: previous ? previous.received : now,
                active: true
            }
            const updated = root.history.slice()
            if (previousIndex >= 0)
                updated[previousIndex] = entry
            else
                updated.unshift(entry)
            root.storeHistory(updated.slice(0, root.historyLimit))
            // Drop bookkeeping for notifications that are gone. Object keys are
            // strings, hence the String()/Number() conversions when comparing ids.
            for (const id in root.meta)        // forget closed notifications
                if (!root.list.some(x => String(x.id) === id) && Number(id) !== n.id) delete root.meta[id]
        }
    }
}
