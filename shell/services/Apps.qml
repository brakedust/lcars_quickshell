pragma Singleton

import Quickshell
import QtQuick

// Application catalogue for the launcher: visible desktop entries, LCARS
// categories, fuzzy search and launching.
Singleton {
    id: root

    // freedesktop.org main categories → LCARS groups. Empty match = everything.
    readonly property var categories: [
        { label: "ALL", match: [] },
        { label: "DEVELOPMENT", match: ["Development"] },
        { label: "GRAPHICS", match: ["Graphics"] },
        { label: "INTERNET", match: ["Network"] },
        { label: "MULTIMEDIA", match: ["AudioVideo", "Audio", "Video"] },
        { label: "OFFICE", match: ["Office"] },
        { label: "EDUCATION", match: ["Education", "Science"] },
        { label: "GAMES", match: ["Game"] },
        { label: "SETTINGS", match: ["Settings"] },
        { label: "SYSTEM", match: ["System"] },
        { label: "UTILITIES", match: ["Utility"] }
    ]

    // Visible entries, de-duplicated by id, sorted by name.
    readonly property var apps: {
        const seen = new Set()
        const out = []
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay || seen.has(e.id)) continue
            seen.add(e.id)
            out.push(e)
        }
        out.sort((a, b) => a.name.localeCompare(b.name))
        return out
    }

    // Categories that have at least one app, with counts: [{ label, match, count }].
    readonly property var groups: categories
        .map(c => Object.assign({ count: apps.filter(e => inCategory(e, c)).length }, c))
        .filter(c => c.count > 0)

    function inCategory(e: DesktopEntry, cat: var): bool {
        return cat.match.length === 0 || cat.match.some(m => e.categories.includes(m))
    }

    // Per-term score; every term must match somewhere. 0 = no match.
    function score(e: DesktopEntry, terms: var): int {
        const name = e.name.toLowerCase()
        const words = name.split(/[\s\-_.]+/)
        const generic = (e.genericName || "").toLowerCase()
        const keywords = e.keywords.join(" ").toLowerCase()
        const id = e.id.toLowerCase()
        const comment = (e.comment || "").toLowerCase()
        let total = 0
        for (const t of terms) {
            const s = name.startsWith(t) ? 100
                : words.some(w => w.startsWith(t)) ? 80
                : name.includes(t) ? 60
                : generic.includes(t) || keywords.includes(t) ? 40
                : id.includes(t) ? 30
                : comment.includes(t) ? 15
                : isSubsequence(t, name) ? 8
                : 0
            if (s === 0) return 0
            total += s
        }
        return total
    }

    function isSubsequence(needle: string, hay: string): bool {
        let i = 0
        for (let j = 0; j < hay.length && i < needle.length; j++)
            if (hay[j] === needle[i]) i++
        return i === needle.length
    }

    function search(query: string, group: var): var {
        const pool = group ? apps.filter(e => inCategory(e, group)) : apps
        const terms = query.toLowerCase().split(/\s+/).filter(t => t !== "")
        if (terms.length === 0) return pool
        return pool
            .map(e => ({ e, s: score(e, terms) }))
            .filter(r => r.s > 0)
            .sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
            .map(r => r.e)
    }

    // Decorative LCARS entry code ("01-0042"), stable per app id.
    function code(e: DesktopEntry): string {
        let h = 0
        for (let i = 0; i < e.id.length; i++) h = (h * 31 + e.id.charCodeAt(i)) >>> 0
        const g = Math.max(1, categories.findIndex((c, i) => i > 0 && inCategory(e, c)))
        return String(g).padStart(2, "0") + "-" + String(h % 10000).padStart(4, "0")
    }

    function iconSource(name: string): string {
        if (!name) return ""
        if (name.startsWith("/")) return "file://" + name
        return Quickshell.iconPath(name, true)
    }

    // kioclient asks KIO to start the app in its own systemd scope
    // (app-<id>@<uuid>.service), so it outlives shell restarts. It wants a file
    // path, so resolve the desktop id against the XDG data dirs first
    // ("kde-foo" may also live at applications/kde/foo.desktop).
    readonly property string launchScript: '
        id="$1"; sub=$(printf %s "$id" | sed "s|-|/|")
        IFS=:
        for d in "${XDG_DATA_HOME:-$HOME/.local/share}" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
            for f in "$d/applications/$id.desktop" "$d/applications/$sub.desktop"; do
                [ -f "$f" ] && exec kioclient exec "$f"
            done
        done
        echo "lcars-launch: no desktop file for $id" >&2; exit 1'

    function launch(e: DesktopEntry): void {
        console.info("launch", e.id)
        Quickshell.execDetached(["sh", "-c", launchScript, "lcars-launch", e.id])
    }
}
