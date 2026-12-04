pragma Singleton

import Quickshell
import QtQuick

// Application catalogue for the launcher: visible desktop entries plus the
// shell's own tools (the LCARS group), categories, fuzzy search and launching.
//
// Singleton (one global instance, used as `Apps` anywhere that imports qs.services).
// Consumers: modules/Launcher.qml (the list, category column, search box) and
// modules/Switcher.qml (icons only). Main API:
//   entries            all launcher entries (apps + LCARS tools), sorted by name
//   groups             categories that have entries, with counts, for the left column
//   search(q, group)   entries of a group matching the query, best match first
//   launch(entry)      start an app (or run an LCARS tool)
//   iconSource(name)   icon name or path -> something an Image can load
//   code(entry)        decorative LCARS number such as "03-4127"
// An "entry" is a Quickshell DesktopEntry (name, genericName, comment, keywords,
// categories, id, icon, noDisplay ...) or, for the shell's own tools, a plain object
// with the same fields plus `lcars: true` and a `run` callback.
Singleton {
    id: root

    // freedesktop.org main categories → LCARS groups. Empty match = everything.
    // `match` lists the desktop-file `Categories=` values that put an app in the group.
    // The LCARS group is special: it holds only the shell's own tools (see inCategory).
    readonly property var categories: [
        { label: "ALL", match: [] },
        { label: "LCARS", match: [], lcars: true },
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

    // The shell's own tools. Same fields as a DesktopEntry so the launcher
    // list, search and code need no special cases; `run` replaces launching.
    // (`() => { ... }` is a JS arrow function stored as a value; launch() calls it.
    // The icon names come from the desktop icon theme.)
    readonly property var lcarsEntries: [
        {
            lcars: true, id: "lcars-monitors", name: "LCARS Monitors",
            genericName: "System monitor selection", comment: "Choose the readouts shown in the left column",
            icon: "utilities-system-monitor", categories: [], keywords: ["cpu", "gpu", "memory", "temperature", "readout", "panel", "configuration"],
            run: () => { Overlays.monitorsOpen = true }
        },
        {
            lcars: true, id: "lcars-config", name: "LCARS Configuration",
            genericName: "Shell settings", comment: "Hide behaviour, scale, panels and wallpaper",
            icon: "preferences-system", categories: [], keywords: ["settings", "configuration", "hide", "autohide", "scale", "wallpaper", "radius", "peek"],
            run: () => { Overlays.configOpen = true }
        },
        {
            lcars: true, id: "lcars-gallery", name: "LCARS Gallery",
            genericName: "Component gallery", comment: "Every LCARS building block, for development",
            icon: "applications-development", categories: [], keywords: ["components", "theme", "design", "development"],
            run: () => { Overlays.galleryOpen = true }
        }
    ]

    // Launcher entries: apps and LCARS tools, sorted by name.
    // (concat() makes a new array, so sort() doesn't reorder lcarsEntries. Properties
    // may refer to ones declared later, like `apps`; being bindings, `entries` is
    // rebuilt whenever `apps` changes.)
    readonly property var entries: lcarsEntries.concat(apps).sort((a, b) => a.name.localeCompare(b.name))

    // Visible entries, de-duplicated by id, sorted by name.
    // DesktopEntries is Quickshell's index of the installed .desktop files. It fills
    // in asynchronously after startup; this binding re-runs when the list changes.
    // `noDisplay` marks entries that are not meant for menus (helpers, URL handlers);
    // the same id can appear twice when found in several XDG data directories.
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
    // Object.assign({count}, c) copies the category's fields onto a fresh object that
    // also carries `count`, leaving `categories` itself untouched.
    readonly property var groups: categories
        .map(c => Object.assign({ count: entries.filter(e => inCategory(e, c)).length }, c))
        .filter(c => c.count > 0)

    // Does entry `e` belong to group `cat`? LCARS tools appear only in the LCARS group
    // and in ALL (the group with an empty match list); apps match when any of their
    // desktop-file categories is listed in `cat.match`.
    function inCategory(e: var, cat: var): bool {
        if (cat.lcars) return e.lcars === true
        if (e.lcars) return cat.match.length === 0
        return cat.match.length === 0 || cat.match.some(m => e.categories.includes(m))
    }

    // Fuzzy relevance of entry `e` for the search terms (already lowercase, from search()).
    // Each term is scored independently by the FIRST rule it satisfies, strongest first:
    //   100  the name starts with the term
    //    80  a word of the name starts with it (words split at whitespace, - _ .)
    //    60  the name contains it
    //    40  the generic name or the keywords contain it
    //    30  the desktop id contains it
    //    15  the comment (description) contains it
    //     8  the term is a subsequence of the name: its letters appear in order with
    //        gaps allowed, so "ffx" finds "firefox"
    //     0  no match
    // Every term must match somewhere (AND), otherwise the whole entry scores 0 and is
    // dropped. The entry's score is the sum over its terms, so stronger matches and
    // matches of more terms rank higher. Returns 0 when the entry doesn't match.
    function score(e: var, terms: var): int {
        const name = e.name.toLowerCase()
        const words = name.split(/[\s\-_.]+/)
        const generic = (e.genericName || "").toLowerCase()
        const keywords = e.keywords.join(" ").toLowerCase()
        const id = e.id.toLowerCase()
        const comment = (e.comment || "").toLowerCase()
        let total = 0
        for (const t of terms) {
            // A chain of `cond ? value : cond ? value : ...` picks the first true case.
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

    // True if the letters of `needle` occur in `hay` in order (not necessarily adjacent):
    // walk through hay and advance in needle each time the current letter is found.
    function isSubsequence(needle: string, hay: string): bool {
        let i = 0
        for (let j = 0; j < hay.length && i < needle.length; j++)
            if (hay[j] === needle[i]) i++
        return i === needle.length
    }

    // Entries of `group` (an element of `groups`; null = all) that match the free-text
    // query, best first. Terms are the whitespace-separated words of the query, so
    // "fire fox" requires both. An empty query returns the whole group in name order.
    // Ties in score are broken alphabetically.
    function search(query: string, group: var): var {
        const pool = group ? entries.filter(e => inCategory(e, group)) : entries
        const terms = query.toLowerCase().split(/\s+/).filter(t => t !== "")
        if (terms.length === 0) return pool
        // Pair each entry with its score, drop non-matches, sort best first.
        return pool
            .map(e => ({ e, s: score(e, terms) }))
            .filter(r => r.s > 0)
            .sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
            .map(r => r.e)
    }

    // Decorative LCARS entry code ("01-0042"), stable per app id.
    // Format "GG-NNNN": GG = index of the entry's first matching group in `categories`
    // (at least 1: ALL, index 0, is skipped, and entries in no group get 01);
    // NNNN = a hash of the id mod 10000. The hash is the classic h*31 + charCode,
    // kept unsigned 32-bit by `>>> 0`.
    function code(e: var): string {
        let h = 0
        for (let i = 0; i < e.id.length; i++) h = (h * 31 + e.id.charCodeAt(i)) >>> 0
        const g = Math.max(1, categories.findIndex((c, i) => i > 0 && inCategory(e, c)))
        return String(g).padStart(2, "0") + "-" + String(h % 10000).padStart(4, "0")
    }

    // Turns an entry's `icon` field into an Image `source`. Desktop files give either
    // an absolute path or an icon-theme name. With `true`, iconPath returns "" rather
    // than a placeholder when the theme has no such icon, so the UI can draw its own fallback.
    function iconSource(name: string): string {
        if (!name) return ""
        if (name.startsWith("/")) return "file://" + name
        return Quickshell.iconPath(name, true)
    }

    // kioclient asks KIO to start the app in its own systemd scope
    // (app-<id>@<uuid>.service), so it outlives shell restarts. It wants a file
    // path, so resolve the desktop id against the XDG data dirs first
    // ("kde-foo" may also live at applications/kde/foo.desktop).
    // The script is a single-quoted string, so nothing in it is expanded by QML.
    // launch() runs it as `sh -c <script> lcars-launch <id>`, which makes "lcars-launch"
    // the shell's $0 (used in messages) and the desktop id $1. `sub` is the id with its
    // first "-" turned into "/". `IFS=:` makes the unquoted ${XDG_DATA_DIRS...} word-split
    // on ":"; the loop tries the user's data dir first, then the system ones, for
    // <dir>/applications/<id>.desktop and then <sub>.desktop. `exec` replaces the shell
    // with kioclient on the first hit; otherwise the script reports an error and fails.
    readonly property string launchScript: '
        id="$1"; sub=$(printf %s "$id" | sed "s|-|/|")
        IFS=:
        for d in "${XDG_DATA_HOME:-$HOME/.local/share}" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
            for f in "$d/applications/$id.desktop" "$d/applications/$sub.desktop"; do
                [ -f "$f" ] && exec kioclient exec "$f"
            done
        done
        echo "lcars-launch: no desktop file for $id" >&2; exit 1'

    // Start an app, or run an LCARS tool's callback. execDetached spawns the process
    // without tying it to the shell, so apps keep running if the shell restarts.
    function launch(e: var): void {
        console.info("launch", e.id)
        if (e.lcars) { e.run(); return }
        // This Flatpak cannot start in this session because its expected
        // per-app document-portal directory is absent. It does not need file
        // access, so launch it in a user scope without the documents portal.
        if (e.id === "io.github.maniacx.BudsLink") {
            Quickshell.execDetached([
                "systemd-run", "--user", "--scope", "--quiet", "--",
                "flatpak", "run", "--no-documents-portal", e.id
            ])
            return
        }
        Quickshell.execDetached(["sh", "-c", launchScript, "lcars-launch", e.id])
    }
}
