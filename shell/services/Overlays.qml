pragma Singleton

import Quickshell
import QtQuick

// Which full-area overlay is open. Launcher and switcher are mutually exclusive.
Singleton {
    property bool launcherOpen: false
    property bool switcherOpen: false

    function setLauncher(open: bool): void {
        if (open) switcherOpen = false
        launcherOpen = open
    }
    function setSwitcher(open: bool): void {
        if (open) launcherOpen = false
        switcherOpen = open
    }
}
