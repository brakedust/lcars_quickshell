import Quickshell
import Quickshell.Io
import QtQuick
import qs.lcars
import qs.dev
import qs.modules
import qs.services

// LCARS shell entry point (run with `qs -c lcars` once installed,
// or `qs -p <repo>/shell` during development).
ShellRoot {
    id: root

    property bool galleryOpen: Quickshell.env("LCARS_GALLERY") === "1"

    Splash { id: splash }

    PlaceholderBar {
        screen: Quickshell.screens[0]
        galleryOpen: root.galleryOpen
        onToggleGallery: root.galleryOpen = !root.galleryOpen
        // Report "desktop ready" once our first surface is up.
        Component.onCompleted: splash.report()
    }

    LazyLoader {
        active: root.galleryOpen
        Gallery {
            onVisibleChanged: if (!visible) root.galleryOpen = false
        }
    }

    IpcHandler {
        target: "gallery"
        function toggle(): void { root.galleryOpen = !root.galleryOpen }
        function open(): void { root.galleryOpen = true }
        function close(): void { root.galleryOpen = false }
    }

    // Dev fallback: live reload occasionally misses an edit (seen in S6 and Phase 1).
    IpcHandler {
        target: "shell"
        function reload(): void { Quickshell.reload(false) }
    }

    IpcHandler {
        target: "theme"
        function setScale(scale: real): void { Theme.uiScale = scale }
        function scale(): real { return Theme.uiScale }
    }
}
