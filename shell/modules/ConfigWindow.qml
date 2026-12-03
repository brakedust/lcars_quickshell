import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Settings overlay ("LCARS CONFIGURATION"). A full-area overlay on the primary screen, like the
// launcher: the frame's rail holds the section list and CLOSE, its top panel holds the title,
// and the main content shows one section at a time. Every control writes through a Config
// setter, which saves config.json, so the choice is kept and the shell reacts at once (the same
// file a hand edit changes). Each row reads its value back from Config, so the buttons always
// show what is in effect. Opened from the launcher's LCARS group or `qs ipc -c lcars call config toggle`.
// Closing (CLOSE, Esc, or a newer overlay taking the chrome) clears Overlays.configOpen; the
// window then fades out, unmaps, and gives the chrome back.
PanelWindow {
    id: root

    // Index into `sections`: the section shown in the main content.
    property int section: 0
    readonly property var sections: ["AUTOHIDE", "DISPLAY", "WALLPAPER", "FONTS", "KEYBOARD"]

    // Open/close lifecycle, as in Launcher.qml: `progress` animates the fade, and `mapped`
    // keeps the surface up until the fade-out has finished.
    readonly property bool open: Overlays.configOpen
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animNormal; easing.type: Theme.easing } }
    property bool mapped: false
    onOpenChanged: {
        if (open) enter()
        else Chrome.release("config")   // the panels swap back while the window fades out
    }
    onProgressChanged: {
        if (progress === 0 && !open) mapped = false
    }
    Component.onCompleted: if (open) enter()
    function enter(): void {
        Chrome.request("config", { rail: [sectionsPart, closePart], topPanel: [titlePart] })
        mapped = true
        Qt.callLater(() => backdrop.forceActiveFocus())
    }

    function close(): void { Overlays.configOpen = false }
    // Next/previous section, wrapping at both ends (same as the launcher's category cycling).
    function cycleSection(delta: int): void {
        section = (section + delta + sections.length) % sections.length
    }

    // A newer overlay took the chrome (newest wins, decision D3): close.
    Connections {
        target: Chrome
        function onDisplaced(id: string): void { if (id === "config") root.close() }
    }

    visible: mapped
    // Full-area layer surface, as the launcher is (see Launcher.qml for why).
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-config"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Chrome parts (Chrome.request), created inside the frame's panels.
    Component {
        id: sectionsPart
        Applet {
            vertical: true
            segmentColor: Theme.white
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.gap
                Repeater {
                    model: root.sections
                    delegate: Button {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: Theme.px(36)
                        labelSize: Theme.fontBody
                        label: modelData
                        active: index === root.section
                        onClicked: root.section = index
                    }
                }
            }
        }
    }
    Component {
        id: closePart
        Applet {
            vertical: true
            segmentColor: Theme.slate700
            Layout.fillHeight: true
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.gap
                Item { Layout.fillHeight: true }
                Button {
                    Layout.fillWidth: true
                    label: "CLOSE"
                    labelSize: Theme.fontBody
                    onClicked: root.close()
                }
            }
        }
    }
    Component {
        id: titlePart
        Applet {
            Layout.fillWidth: true
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.px(24)
                Label {
                    text: "LCARS CONFIGURATION"
                    color: Theme.blue
                    size: Theme.font(30)
                }
                Label {
                    text: "SAVED TO CONFIG.JSON"
                    color: Theme.blueDim
                    size: Theme.fontBody
                }
                Item { Layout.fillWidth: true }
                Box {
                    implicitWidth: Theme.px(150)
                    implicitHeight: Theme.px(30)
                    label: root.sections[root.section]
                }
            }
        }
    }

    // The wallpaper ids come from the manifest that prescale.sh writes into the cache.
    FileView {
        id: manifestFile
        path: Config.cacheDir + "/wallpapers/wallpapers.json"
        printErrors: false
        JsonAdapter { id: manifest; property var images: [] }
    }

    // A labelled row: the title and hint on the left, the controls (the default children) on the right.
    component SettingRow: RowLayout {
        property string title: ""
        property string hint: ""
        // Index of the section (root.sections) this row belongs to; hidden rows take no space.
        property int page: 0
        default property alias controls: slot.data
        visible: page === root.section
        Layout.fillWidth: true
        spacing: Theme.px(16)

        ColumnLayout {
            // Fixed width so every row's controls start in the same column, whatever the hint length.
            Layout.preferredWidth: Theme.px(300)
            Layout.minimumWidth: Theme.px(300)
            Layout.maximumWidth: Theme.px(300)
            Layout.alignment: Qt.AlignTop
            spacing: Theme.px(2)
            Label { text: title; color: Theme.slate100; size: Theme.fontBody }
            Label {
                text: hint
                color: Theme.slate700
                size: Theme.fontLabel
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
        }
        // Flow wraps the options onto a second line when the row is too narrow for them.
        Flow {
            id: slot
            Layout.fillWidth: true
            spacing: Theme.px(8)
        }
    }

    // Integer value with − and + buttons. `setter` is called with the new (clamped) value.
    component Stepper: RowLayout {
        property int value: 0
        property int minimum: 0
        property int maximum: 100
        property int step: 1
        property string unit: ""
        property var setter: null

        function nudge(delta: int): void {
            const next = Math.max(minimum, Math.min(maximum, value + delta))
            if (next !== value) setter(next)
        }

        spacing: Theme.px(8)
        Button { label: "−"; implicitWidth: Theme.px(64); onClicked: nudge(-step) }
        Label {
            text: value + unit
            color: Theme.blue
            size: Theme.fontValue
            horizontalAlignment: Text.AlignHCenter
            Layout.preferredWidth: Theme.px(150)
        }
        Button { label: "+"; implicitWidth: Theme.px(64); onClicked: nudge(step) }
    }

    // Tiny helper so a row of option buttons stays readable: the active option is lit.
    component Choice: Button {
        implicitWidth: Theme.px(140)
        labelSize: Theme.fontLabel
    }

    // Opaque backdrop that hides the desktop; it holds keyboard focus (Esc, Tab, Shift+Tab).
    // Section buttons take no focus, so the focus stays here after a click.
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.black
        opacity: root.progress
        focus: true
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Escape: root.close(); break
            case Qt.Key_Tab: root.cycleSection(1); break
            // Shift+Tab arrives as Key_Backtab, not Key_Tab.
            case Qt.Key_Backtab: root.cycleSection(-1); break
            default: return
            }
            event.accepted = true
        }
    }

    Flickable {
        anchors { fill: parent; margins: Theme.px(16) }
        opacity: root.progress
        contentHeight: column.implicitHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: column
            width: parent.width
            spacing: Theme.px(14)

            SettingRow {
                page: 0
                title: "HIDE SPEED"
                hint: "Milliseconds per part of the hide animation"
                Stepper {
                    value: Config.retractMs
                    minimum: 50; maximum: 1000; step: 50; unit: " MS"
                    setter: v => Config.setRetractMs(v)
                }
            }

            SettingRow {
                page: 0
                title: "WINDOW RESIZE"
                hint: "Maximized windows follow the animation, or resize once at the end"
                Choice { label: "FOLLOW"; active: Config.animateWindows; onClicked: Config.setAnimateWindows(true) }
                Choice { label: "RESIZE ONCE"; active: !Config.animateWindows; onClicked: Config.setAnimateWindows(false) }
            }

            SettingRow {
                page: 0
                title: "ZONE UPDATE"
                hint: "How often windows are resized while the frame animates"
                Stepper {
                    value: Config.zoneIntervalMs
                    minimum: 16; maximum: 200; step: 6; unit: " MS"
                    setter: v => Config.setZoneIntervalMs(v)
                }
            }

            SettingRow {
                page: 0
                title: "APPLET PEEK"
                hint: "Click a rail applet to slide it out while its panel is hidden"
                Choice { label: "ON"; active: Config.appletPeek; onClicked: Config.setAppletPeek(true) }
                Choice { label: "OFF"; active: !Config.appletPeek; onClicked: Config.setAppletPeek(false) }
            }

            SettingRow {
                page: 1
                title: "UI SCALE"
                hint: "Multiplies every size in the shell"
                Repeater {
                    model: [0.75, 1.0, 1.25, 1.5, 2.0]
                    Choice {
                        required property real modelData
                        label: modelData.toFixed(2)
                        active: Math.abs(Config.uiScale - modelData) < 0.001
                        onClicked: Config.setUiScale(modelData)
                    }
                }
            }

            SettingRow {
                page: 1
                title: "PRIMARY SCREEN"
                hint: "The screen with the left column and elbows"
                Choice {
                    label: "AUTO"
                    active: Config.primaryScreen === ""
                    onClicked: Config.setPrimaryScreen("")
                }
                Repeater {
                    model: Quickshell.screens
                    Choice {
                        required property var modelData
                        label: modelData.name
                        active: Config.primaryScreen === modelData.name
                        onClicked: Config.setPrimaryScreen(modelData.name)
                    }
                }
            }

            SettingRow {
                page: 1
                title: "PANEL BUTTON RADIUS"
                hint: "Corner radius of panel buttons, in logical pixels"
                Stepper {
                    value: Config.panelButtonRadius
                    minimum: 0; maximum: 20; step: 1; unit: " PX"
                    setter: v => Config.setPanelButtonRadius(v)
                }
            }

            SettingRow {
                page: 1
                title: "RAIL THICKNESS"
                hint: "Thickness of every rail, in logical pixels"
                Stepper {
                    value: Config.railThickness
                    minimum: 6; maximum: 30; step: 1; unit: " PX"
                    setter: v => Config.setRailThickness(v)
                }
            }

            SettingRow {
                page: 1
                title: "HIDDEN APPLET REVEAL"
                hint: "How a hidden applet's rail segment opens it: click, or hover"
                Choice { label: "CLICK"; active: !Config.hoverReveal; onClicked: Config.setRevealMode("click") }
                Choice { label: "HOVER"; active: Config.hoverReveal; onClicked: Config.setRevealMode("hover") }
            }

            SettingRow {
                page: 1
                title: "TOP HANDLE WIDTH"
                hint: "Width of the top and bottom hide handles, in logical pixels"
                Stepper {
                    value: Config.topHandleWidth
                    minimum: 4; maximum: 60; step: 1; unit: " PX"
                    setter: v => Config.setTopHandleWidth(v)
                }
            }

            SettingRow {
                page: 1
                title: "LAUNCHER STYLE"
                hint: "Which launcher Meta+Space opens. Classic is the original; LCARS is the second design"
                Choice { label: "CLASSIC"; active: Config.launcherStyle === "classic"; onClicked: Config.setLauncherStyle("classic") }
                Choice { label: "LCARS"; active: Config.launcherStyle === "lcars"; onClicked: Config.setLauncherStyle("lcars") }
            }

            SettingRow {
                page: 1
                title: "NOTIFICATION STYLE"
                hint: "Apply the original card or the pill treatment to popups and history"
                Choice { label: "CLASSIC"; active: Config.notificationStyle === "classic"; onClicked: Config.setNotificationStyle("classic") }
                Choice { label: "PILL"; active: Config.notificationStyle === "pill"; onClicked: Config.setNotificationStyle("pill") }
            }

            SettingRow {
                page: 1
                title: "APPLET MARGIN"
                hint: "How far a rail segment extends past its applet, in logical pixels"
                Stepper {
                    value: Config.appletMargin
                    minimum: 0; maximum: 20; step: 1; unit: " PX"
                    setter: v => Config.setAppletMargin(v)
                }
            }

            SettingRow {
                page: 1
                title: "OVERLAY SWAP"
                hint: "How the panels trade places when an overlay opens"
                Choice { label: "TUCK"; active: Config.overlaySwap === "tuck"; onClicked: Config.setOverlaySwap("tuck") }
                Choice { label: "ROLL"; active: Config.overlaySwap === "roll"; onClicked: Config.setOverlaySwap("roll") }
                Choice { label: "CASCADE"; active: Config.overlaySwap === "cascade"; onClicked: Config.setOverlaySwap("cascade") }
                Choice { label: "COLOUR"; active: Config.overlaySwap === "colour"; onClicked: Config.setOverlaySwap("colour") }
            }

            SettingRow {
                page: 2
                title: "MODE"
                hint: "Rotate the set, keep one image, or show the starfield"
                Choice { label: "ROTATE"; active: Config.wallpaperMode === "rotate"; onClicked: Config.setWallpaperMode("rotate") }
                Choice { label: "FIXED"; active: Config.wallpaperMode === "fixed"; onClicked: Config.setWallpaperMode("fixed") }
                Choice { label: "STARFIELD"; active: Config.wallpaperMode === "starfield"; onClicked: Config.setWallpaperMode("starfield") }
            }

            SettingRow {
                page: 2
                title: "ROTATION INTERVAL"
                hint: "Minutes between images in rotate mode"
                Stepper {
                    value: Config.wallpaperIntervalMin
                    minimum: 1; maximum: 240; step: 5; unit: " MIN"
                    setter: v => Config.setWallpaperIntervalMin(v)
                }
            }

            SettingRow {
                page: 2
                title: "FIXED IMAGE"
                hint: "The image shown in fixed mode"
                Flow {
                    Layout.fillWidth: true
                    spacing: Theme.px(8)
                    Repeater {
                        model: manifest.images
                        Choice {
                            required property var modelData
                            label: modelData.id
                            active: Config.wallpaperFixed === modelData.id
                            onClicked: Config.setWallpaperFixed(modelData.id)
                        }
                    }
                }
            }

            SettingRow {
                page: 3
                title: "MICRO FONT"
                hint: "Smallest size: codes and captions, in logical pixels before UI scale"
                Stepper {
                    value: Config.fontMicro
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontMicro(v)
                }
            }

            SettingRow {
                page: 3
                title: "LABEL FONT"
                hint: "Row labels and small readouts"
                Stepper {
                    value: Config.fontLabel
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontLabel(v)
                }
            }

            SettingRow {
                page: 3
                title: "BODY FONT"
                hint: "Body text and buttons"
                Stepper {
                    value: Config.fontBody
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontBody(v)
                }
            }

            SettingRow {
                page: 3
                title: "ITEM FONT"
                hint: "Task and item text"
                Stepper {
                    value: Config.fontItem
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontItem(v)
                }
            }

            SettingRow {
                page: 3
                title: "VALUE FONT"
                hint: "Readout values"
                Stepper {
                    value: Config.fontValue
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontValue(v)
                }
            }

            SettingRow {
                page: 3
                title: "HEADLINE FONT"
                hint: "Section and overlay headings"
                Stepper {
                    value: Config.fontHeadline
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontHeadline(v)
                }
            }

            SettingRow {
                page: 3
                title: "DISPLAY FONT"
                hint: "Clock and stardate"
                Stepper {
                    value: Config.fontDisplay
                    minimum: 8; maximum: 72; step: 1; unit: " PX"
                    setter: v => Config.setFontDisplay(v)
                }
            }

            SettingRow {
                page: 4
                title: "CONFIGURATION"
                hint: "Opens and closes this overlay"
                Label { text: "META + ,"; color: Theme.blue; size: Theme.fontValue }
            }

            SettingRow {
                page: 4
                title: "LAUNCHER"
                hint: "Opens the launcher. Opening it from here hands the chrome over to it"
                Label { text: "META + SPACE"; color: Theme.blue; size: Theme.fontValue }
                Button {
                    label: "OPEN"
                    implicitWidth: Theme.px(140)
                    labelSize: Theme.fontLabel
                    onClicked: Overlays.setLauncher(true)
                }
            }

            SettingRow {
                page: 4
                title: "SWITCHER"
                hint: "Opens the window switcher"
                Label { text: "META + X"; color: Theme.blue; size: Theme.fontValue }
                Button {
                    label: "OPEN"
                    implicitWidth: Theme.px(140)
                    labelSize: Theme.fontLabel
                    onClicked: Overlays.setSwitcher(true)
                }
            }

            SettingRow {
                page: 4
                title: "INSIDE AN OVERLAY"
                hint: "Esc closes it. Tab and Shift+Tab move between its sections"
                Label { text: "ESC  ·  TAB  ·  SHIFT + TAB"; color: Theme.blue; size: Theme.fontValue }
            }
        }
    }
}
