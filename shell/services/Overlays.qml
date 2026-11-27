pragma Singleton

import Quickshell
import QtQuick

// Which full-area overlay is open (launcher and switcher are mutually exclusive),
// plus the floating tool windows opened from the launcher's LCARS group.
Singleton {
    property bool launcherOpen: false
    property bool switcherOpen: false
    property bool galleryOpen: Quickshell.env("LCARS_GALLERY") === "1"
    property bool monitorsOpen: false

    function setLauncher(open: bool): void {
        if (open) switcherOpen = false
        launcherOpen = open
    }
    function setSwitcher(open: bool): void {
        if (open) launcherOpen = false
        switcherOpen = open
    }
}
