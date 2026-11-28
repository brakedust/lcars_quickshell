pragma Singleton

import Quickshell
import QtQuick

// Which full-area overlay is open (launcher and switcher are mutually exclusive),
// plus the floating tool windows opened from the launcher's LCARS group.
//
// A singleton holding only plain flags: the windows themselves (modules/Launcher,
// Switcher; the Gallery and MonitorPicker via LazyLoaders in shell.qml) bind their
// visibility to these, so setting a flag from anywhere (IPC commands, the ACCESS
// elbow, launcher entries in Apps.lcarsEntries) opens or closes the window.
// `property bool x: v` declares a mutable property with an initial value; assigning
// it notifies everything bound to it.
// Use setLauncher()/setSwitcher() rather than assigning launcherOpen/switcherOpen
// directly: they close the other overlay so only one is ever open.
Singleton {
    property bool launcherOpen: false
    property bool switcherOpen: false
    // Dev convenience: start the shell with LCARS_GALLERY=1 to open the gallery at once.
    property bool galleryOpen: Quickshell.env("LCARS_GALLERY") === "1"
    property bool monitorsOpen: false
    property bool configOpen: false

    function setLauncher(open: bool): void {
        if (open) switcherOpen = false
        launcherOpen = open
    }
    function setSwitcher(open: bool): void {
        if (open) launcherOpen = false
        switcherOpen = open
    }
}
