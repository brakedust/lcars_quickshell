import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.lcars

// Dev window showing every component of qs.lcars (lcars/*.qml), laid out like
// mockups/ver03/components.svg so the two can be compared side by side.
// Open it from the launcher's LCARS group ("LCARS Gallery") or with
// `qs ipc -c lcars call gallery toggle`; shell.qml loads it on demand
// (LazyLoader bound to Overlays.galleryOpen), or at startup with LCARS_GALLERY=1.
//
// The UI SCALE buttons set Theme.uiScale for the whole shell (handy for checking
// layouts from HD to 4K); the value is temporary and config.json's uiScale wins
// again when it changes. Text such as the "BAR" section title and the "SINGLE BAR"
// note keeps the old name of the rail (the component is Rail).
//
// FloatingWindow is Quickshell's ordinary top-level desktop window (a normal
// movable, resizable window, not part of the layer-shell frame). The rest is
// plain QtQuick: Flickable (scroll area), ColumnLayout/RowLayout (stack their
// children), Repeater (one delegate per model item).
FloatingWindow {
    // `id` names this object for use in expressions elsewhere in the file.
    id: root

    title: "LCARS component gallery"
    implicitWidth: 1220
    implicitHeight: 900
    color: Theme.black

    // `component Name: Type { ... }` is an inline component: a reusable type private
    // to this file. Section = a headline row (title + note) above a column of demos.
    // `default property alias body: content.data` makes a Section's children, as
    // written between its braces below, land inside the inner `content` column
    // instead of becoming siblings of the header row (`default` = the property that
    // receives unparented children; `alias` = another name for an existing property).
    component Section: ColumnLayout {
        id: section
        property string title
        property string note
        default property alias body: content.data
        spacing: Theme.gap * 2
        Layout.fillWidth: true
        RowLayout {
            spacing: Theme.px(14)
            Label { text: section.title; color: Theme.blue; size: Theme.fontValue }
            Label { text: section.note; color: Theme.slate700; size: Theme.fontLabel }
        }
        ColumnLayout { id: content; spacing: Theme.gap * 2; Layout.fillWidth: true }
    }

    // The window scrolls vertically when the sections are taller than the window.
    Flickable {
        anchors.fill: parent
        anchors.margins: Theme.px(30)
        contentHeight: column.implicitHeight
        clip: true

        ColumnLayout {
            id: column
            width: parent.width
            // Theme.px(n) scales a base pixel size by the UI scale (whole pixels).
            spacing: Theme.px(28)

            // Five scale buttons; the one matching the current Theme.uiScale is lit.
            // In a Repeater, `modelData` is the current array item; `required property`
            // declares that the delegate receives it from the Repeater.
            Section {
                title: "UI SCALE"
                note: "THEME.UISCALE · ALL METRICS AND FONTS FOLLOW"
                RowLayout {
                    spacing: Theme.gap
                    Repeater {
                        model: [0.75, 1.0, 1.25, 1.5, 2.0]
                        delegate: Button {
                            required property real modelData
                            label: modelData.toFixed(2)
                            implicitWidth: Theme.px(90)
                            // Compare with a tolerance: floats are rarely exactly equal.
                            active: Math.abs(Theme.uiScale - modelData) < 0.001
                            onClicked: Theme.uiScale = modelData
                        }
                    }
                }
            }

            // The same Elbow shape in all four orientations (`corner`), mirrored.
            Section {
                title: "ELBOW"
                note: "ONE SHAPE, MIRRORED · COLUMN " + Theme.columnWidth + " · ARM " + Theme.railThickness
                      + " · R " + Theme.elbowOuterRadius + " / " + Theme.elbowInnerRadius
                RowLayout {
                    spacing: Theme.px(40)
                    Elbow { corner: "topLeft"; label: "03-9168" }
                    Elbow { corner: "topRight"; label: "TOP RIGHT" }
                    Elbow { corner: "bottomLeft"; label: "ACCESS" }
                    Elbow { corner: "bottomRight"; label: "04-11" }
                }
            }

            // FrameEdge = elbow + rail + panel + hairline for one top/bottom screen edge.
            // Children written inside it are placed in its panel row; the empty
            // `Item { Layout.fillWidth: true }` is a spacer that pushes what follows to
            // the right. `Layout.*` attached properties tell a layout how to size a child.
            // The third edge has no elbow (as on a secondary screen) and starts with pill caps.
            Section {
                title: "FRAME EDGE"
                note: "ELBOW + SINGLE BAR + CONTENT ROW + HAIRLINE · TOP / BOTTOM / NO ELBOW (SECONDARY)"
                FrameEdge {
                    Layout.fillWidth: true
                    edge: "top"
                    elbowLabel: "03-9168"
                    ColumnLayout {
                        spacing: 0
                        Label { text: "STARDATE"; color: Theme.blue; size: Theme.fontLabel }
                        Label { text: "2026.11.26"; color: Theme.coral; size: Theme.fontValue }
                    }
                    Button { label: "ACTIVE"; active: true }
                    Button { label: "ITEM" }
                    Item { Layout.fillWidth: true }
                    Button { label: "TERMINAL" }
                }
                FrameEdge {
                    Layout.fillWidth: true
                    edge: "bottom"
                    elbowLabel: "ACCESS"
                    Button { label: "KONSOLE"; active: true }
                    Button { label: "FIREFOX" }
                    Item { Layout.fillWidth: true }
                }
                FrameEdge {
                    Layout.fillWidth: true
                    edge: "top"
                    elbow: false
                    leadLabel: "DP-2"
                    Label { text: "SECONDARY SCREEN · PILL CAPS"; color: Theme.slate300; size: Theme.fontItem }
                }
            }

            Section {
                title: "BOX"
                note: "OUTLINE · PANEL · HIGHLIGHT · PRIMARY"
                RowLayout {
                    spacing: Theme.px(20)
                    Box { variant: "outline"; label: "LCARS 40457" }
                    Box { variant: "panel"; label: "LIBRARY ACCESS" }
                    Box { variant: "highlight"; label: "SELECTED" }
                    Box { variant: "primary"; label: "PRIMARY" }
                }
            }

            // Button: `active` = lit state, `primary` = filled style, `enabled: false` greys
            // it out. The last one counts its own clicks: `property int n` adds a new
            // property to just this instance, and `onClicked` is the handler of the
            // `clicked` signal.
            Section {
                title: "BUTTON"
                note: "NORMAL · ACTIVE · PRIMARY · ALERT · DISABLED — HOVER AND PRESS ANY OF THEM"
                RowLayout {
                    spacing: Theme.px(20)
                    Button { label: "ENGAGE" }
                    Button { label: "ENGAGE"; active: true }
                    Button { label: "ENGAGE"; primary: true }
                    Button { label: "ENGAGE"; enabled: false }
                    Button {
                        property int n: 0
                        label: "CLICKS " + n
                        onClicked: n++
                    }
                }
            }

            Section {
                title: "PILL"
                note: "CAPS: BOTH / LEFT / RIGHT / NONE"
                RowLayout {
                    spacing: Theme.px(20)
                    Pill { leftCap: true; rightCap: true; label: "BOTH"; color: Theme.coral; implicitWidth: Theme.px(200) }
                    Pill { leftCap: true; label: "LEFT"; color: Theme.coral; implicitWidth: Theme.px(200) }
                    Pill { rightCap: true; label: "RIGHT"; color: Theme.coral; implicitWidth: Theme.px(200) }
                    Pill { label: "NONE"; color: Theme.coral; implicitWidth: Theme.px(200) }
                }
            }

            // A Rail: the thin segmented strip along a frame edge. The first uses the
            // standard segments; the second passes its own `segments` list, where
            // `width` is a base pixel size (scaled by uiScale) or "fill" to take the
            // leftover space, and `cap` rounds an end.
            Section {
                title: "BAR"
                note: "STANDARD FRAME BAR · CUSTOM SEGMENTS WITH STRETCH FILLER"
                Rail { Layout.fillWidth: true }
                Rail {
                    Layout.fillWidth: true
                    thickness: Theme.rowHeight
                    segments: [
                        { width: 60, color: Theme.slate500, cap: "left" },
                        { width: 194, color: Theme.blue, label: "SEGMENT" },
                        { width: 34, color: Theme.slate700 },
                        { width: "fill", color: Theme.slate300, label: "FILLER (STRETCH)" },
                        { width: 134, color: Theme.coral },
                        { width: 174, color: Theme.slate100, cap: "right", label: "END CAP" }
                    ]
                }
            }

            // Keypad's `activated(index)` signal carries the clicked cell; the handler
            // `index => current = index` (a JS arrow function) lights it. The Hairline
            // is the thin frame line on the left of a content region.
            Section {
                title: "KEYPAD · HAIRLINE"
                note: "DESKTOPS / QUICK ACTIONS · 1.5 PX ROUNDED INNER CORNER + SCROLL MARK"
                RowLayout {
                    spacing: Theme.px(60)
                    Keypad {
                        id: keypad
                        labels: ["1", "2", "3", "4", "5", "6", "7", "8"]
                        current: 2
                        onActivated: index => current = index
                    }
                    Hairline {
                        Layout.preferredWidth: Theme.px(400)
                        Layout.preferredHeight: Theme.px(130)
                        topCorner: true
                        bottomCorner: true
                        scrollMark: true
                        color: Theme.slate700     // brighter than the real hairline so it shows here
                    }
                }
            }

            // One swatch per palette token. The delegate looks the colour up by name:
            // `Theme[name]` is JS bracket access to the Theme property called `name`;
            // `parent` is the enclosing ColumnLayout, which holds the name.
            // The second row shows the type scale (Theme.font* sizes).
            Section {
                title: "PALETTE · TYPE"
                note: "THEME TOKENS"
                RowLayout {
                    spacing: Theme.gap
                    Repeater {
                        model: ["slate900", "slate700", "slate500", "slate300", "slate100", "white",
                                "coral", "blue", "blueDim", "red", "hairline"]
                        delegate: ColumnLayout {
                            required property string modelData
                            spacing: Theme.gap
                            Rectangle {
                                implicitWidth: Theme.px(90)
                                implicitHeight: Theme.px(30)
                                color: Theme[parent.modelData]
                            }
                            Label { text: parent.modelData; color: Theme.slate700; size: Theme.fontMicro }
                        }
                    }
                }
                RowLayout {
                    spacing: Theme.px(24)
                    Label { text: "DISPLAY 17:23"; color: Theme.coral; size: Theme.fontDisplay }
                    Label { text: "HEADLINE"; color: Theme.coral; size: Theme.fontHeadline }
                    Label { text: "VALUE 61%"; color: Theme.coral; size: Theme.fontValue }
                    Label { text: "TITLE BLUE"; color: Theme.blue; size: Theme.fontItem }
                    Label { text: "BODY SLATE 0123456789"; size: Theme.fontBody }
                    Label { text: "SUBTITLE"; color: Theme.blueDim; size: Theme.fontLabel }
                }
            }
        }
    }
}
