pragma Singleton

import Quickshell
import QtQuick
import qs.lcars

// The LCARS chrome: the left rail, top panel and bottom panel that an active overlay takes
// over from the desktop (tool-window-chrome-plan.md, section 4.1).
//
// An overlay calls request(id, parts) to take the chrome and release(id) to give it back.
// Each part is a list of Components, one per Applet (lcars/Applet.qml); the frames create
// them directly inside their panels, because the rail finds applets among a panel's
// children. Ownership is single: a new request displaces the current owner (`displaced`,
// newest wins), and only the owner can release.
Singleton {
    id: root

    property string owner: ""
    readonly property bool active: owner !== ""

    // 0 = desktop chrome, 1 = overlay chrome. It animates between the two, so the panels can
    // swap over time (see the swap styles in the frame components). The parts stay in place
    // until a release has finished animating back to 0. Set it with the functions below.
    property real swap: 0
    Behavior on swap { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }

    // True while one overlay hands the chrome to another: the overlay chrome slides out, the
    // new parts are installed while it is off screen, and they slide back in. The desktop
    // items stay hidden for the whole handover.
    property bool handover: false
    property var pendingParts: null

    property var rail: []
    property var topPanel: []
    property var bottomPanel: []

    onSwapChanged: {
        if (handover) {
            if (swap === 0) installPending()
            else if (swap === 1) handover = false
        } else if (swap === 0 && !active) {
            clearParts()
        }
    }

    // The level the primary frame shows while an overlay is active: 0 = full (decision D1).
    readonly property int minLevel: 0

    // Emitted with the id of an overlay that has just lost the chrome to a newer one.
    signal displaced(string id)

    function request(id: string, parts: var): void {
        if (owner === id) {
            setParts(parts)
            return
        }
        if (owner === "" && swap === 0) {
            // Contents first, so the frame builds the new panels once, when `owner` flips.
            setParts(parts)
            owner = id
            swap = 1
            return
        }
        // Newest wins: a displaced overlay closes, and its chrome slides out before the new
        // parts slide in. The same happens when the desktop chrome is still animating back in.
        if (owner !== "") displaced(owner)
        owner = id
        pendingParts = parts
        handover = true
        swap = 0
        // `swap` is already 0 when the animation back has ended, so no change signal would
        // come; install straight away in that case.
        if (swap === 0) installPending()
    }

    function release(id: string): void {
        if (owner !== id) return
        owner = ""
        handover = false
        pendingParts = null
        swap = 0
        if (swap === 0) clearParts()
    }

    function installPending(): void {
        if (!active) {
            handover = false
            pendingParts = null
            return
        }
        setParts(pendingParts)
        pendingParts = null
        swap = 1
    }

    function setParts(parts: var): void {
        rail = parts.rail ?? []
        topPanel = parts.topPanel ?? []
        bottomPanel = parts.bottomPanel ?? []
    }

    function clearParts(): void {
        rail = []
        topPanel = []
        bottomPanel = []
    }

    // Cascade style: applet `index` (0 = first) of a swap that is `progress` (0..1) along.
    // Each applet starts 0.2 after the one before it, up to 0.4 in, and takes 0.6 to finish.
    function stagger(progress: real, index: int): real {
        const delay = Math.min(index * 0.2, 0.4)
        return Math.max(0, Math.min(1, (progress - delay) / 0.6))
    }
}
