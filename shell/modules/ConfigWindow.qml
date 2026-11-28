import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Tool window for the shell's settings. Every control writes through a Config setter, which
// saves config.json, so the choice is kept and the shell reacts at once (the same file a
// hand edit changes). Each row reads its value back from Config, so the buttons always show
// what is in effect. Created on demand by a LazyLoader in shell.qml while Overlays.configOpen
// is true; opened from the launcher's LCARS group or `qs ipc -c lcars call config toggle`.
// Closing the window (CLOSE, or the window manager) sets `visible` to false, and shell.qml's
// `onVisibleChanged` then clears Overlays.configOpen, which unloads it.
FloatingWindow {
    id: root

    title: "LCARS configuration"
    implicitWidth: Theme.px(900)
    implicitHeight: Theme.px(860)
    color: Theme.black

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
        default property alias controls: slot.data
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

    Flickable {
        anchors { fill: parent; margins: Theme.px(24) }
        contentHeight: column.implicitHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: column
            width: parent.width
            spacing: Theme.px(14)

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.px(14)
                Label { text: "SHELL CONFIGURATION"; color: Theme.blue; size: Theme.fontValue }
                Label {
                    text: "SAVED TO CONFIG.JSON"
                    color: Theme.slate700
                    size: Theme.fontLabel
                    Layout.fillWidth: true
                }
                Button { label: "CLOSE"; onClicked: root.visible = false }
            }

            Label { text: "AUTOHIDE"; color: Theme.slate300; size: Theme.fontBody }

            SettingRow {
                title: "HIDE MODE"
                hint: "What AUTOHIDE switches to from the full frame"
                Choice { label: "RAILS"; active: Config.autohideMode === "rails"; onClicked: Config.setAutohideMode("rails") }
                Choice { label: "HIDDEN"; active: Config.autohideMode === "hidden"; onClicked: Config.setAutohideMode("hidden") }
            }

            SettingRow {
                title: "HIDE SPEED"
                hint: "Milliseconds per part of the hide animation"
                Stepper {
                    value: Config.retractMs
                    minimum: 50; maximum: 1000; step: 50; unit: " MS"
                    setter: v => Config.setRetractMs(v)
                }
            }

            SettingRow {
                title: "HIDE ORDER"
                hint: "Which part moves first when hiding"
                Choice { label: "LEFT FIRST"; active: !Config.edgesFirst; onClicked: Config.setEdgesFirst(false) }
                Choice { label: "EDGES FIRST"; active: Config.edgesFirst; onClicked: Config.setEdgesFirst(true) }
            }

            SettingRow {
                title: "WINDOW RESIZE"
                hint: "Maximized windows follow the animation, or resize once at the end"
                Choice { label: "FOLLOW"; active: Config.animateWindows; onClicked: Config.setAnimateWindows(true) }
                Choice { label: "RESIZE ONCE"; active: !Config.animateWindows; onClicked: Config.setAnimateWindows(false) }
            }

            SettingRow {
                title: "ZONE UPDATE"
                hint: "How often windows are resized while the frame animates"
                Stepper {
                    value: Config.zoneIntervalMs
                    minimum: 16; maximum: 200; step: 6; unit: " MS"
                    setter: v => Config.setZoneIntervalMs(v)
                }
            }

            SettingRow {
                title: "APPLET PEEK"
                hint: "Click a rail applet to slide it out in Rails mode"
                Choice { label: "ON"; active: Config.appletPeek; onClicked: Config.setAppletPeek(true) }
                Choice { label: "OFF"; active: !Config.appletPeek; onClicked: Config.setAppletPeek(false) }
            }

            Label { text: "DISPLAY"; color: Theme.slate300; size: Theme.fontBody }

            SettingRow {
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
                title: "PANEL BUTTON RADIUS"
                hint: "Corner radius of panel buttons, in logical pixels"
                Stepper {
                    value: Config.panelButtonRadius
                    minimum: 0; maximum: 20; step: 1; unit: " PX"
                    setter: v => Config.setPanelButtonRadius(v)
                }
            }

            Label { text: "WALLPAPER"; color: Theme.slate300; size: Theme.fontBody }

            SettingRow {
                title: "MODE"
                hint: "Rotate the set, keep one image, or show the starfield"
                Choice { label: "ROTATE"; active: Config.wallpaperMode === "rotate"; onClicked: Config.setWallpaperMode("rotate") }
                Choice { label: "FIXED"; active: Config.wallpaperMode === "fixed"; onClicked: Config.setWallpaperMode("fixed") }
                Choice { label: "STARFIELD"; active: Config.wallpaperMode === "starfield"; onClicked: Config.setWallpaperMode("starfield") }
            }

            SettingRow {
                title: "ROTATION INTERVAL"
                hint: "Minutes between images in rotate mode"
                Stepper {
                    value: Config.wallpaperIntervalMin
                    minimum: 1; maximum: 240; step: 5; unit: " MIN"
                    setter: v => Config.setWallpaperIntervalMin(v)
                }
            }

            SettingRow {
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
        }
    }
}
