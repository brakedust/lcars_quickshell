pragma Singleton

import Quickshell
import QtQuick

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

    property var rail: []
    property var topPanel: []
    property var bottomPanel: []

    // The level the primary frame shows while an overlay is active: 0 = full (decision D1).
    readonly property int minLevel: 0

    // Emitted with the id of an overlay that has just lost the chrome to a newer one.
    signal displaced(string id)

    function request(id: string, parts: var): void {
        if (owner !== "" && owner !== id) displaced(owner)
        // Contents first, so the frame builds the new panels once, when `owner` flips.
        rail = parts.rail ?? []
        topPanel = parts.topPanel ?? []
        bottomPanel = parts.bottomPanel ?? []
        owner = id
    }

    function release(id: string): void {
        if (owner !== id) return
        rail = []
        topPanel = []
        bottomPanel = []
        owner = ""
    }
}
