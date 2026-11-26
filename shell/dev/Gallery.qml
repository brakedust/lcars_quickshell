import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.lcars

// Dev window showing every Phase 1 component, laid out like
// mockups/ver03/components.svg so the two can be compared side by side.
// Toggle: `qs ipc -c lcars call gallery toggle` or the GALLERY button.
FloatingWindow {
    id: root

    title: "LCARS component gallery"
    implicitWidth: 1220
    implicitHeight: 900
    color: Theme.black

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

    Flickable {
        anchors.fill: parent
        anchors.margins: Theme.px(30)
        contentHeight: column.implicitHeight
        clip: true

        ColumnLayout {
            id: column
            width: parent.width
            spacing: Theme.px(28)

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
                            active: Math.abs(Theme.uiScale - modelData) < 0.001
                            onClicked: Theme.uiScale = modelData
                        }
                    }
                }
            }

            Section {
                title: "ELBOW"
                note: "ONE SHAPE, MIRRORED · COLUMN " + Theme.columnWidth + " · ARM " + Theme.barThickness
                      + " · R " + Theme.elbowOuterRadius + " / " + Theme.elbowInnerRadius
                RowLayout {
                    spacing: Theme.px(40)
                    Elbow { corner: "topLeft"; label: "03-9168" }
                    Elbow { corner: "topRight"; label: "TOP RIGHT" }
                    Elbow { corner: "bottomLeft"; label: "ACCESS" }
                    Elbow { corner: "bottomRight"; label: "04-11" }
                }
            }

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
                    Button { label: "SESSION"; alert: true }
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
                note: "OUTLINE · ALERT · PANEL · HIGHLIGHT · PRIMARY"
                RowLayout {
                    spacing: Theme.px(20)
                    Box { variant: "outline"; label: "LCARS 40457" }
                    Box { variant: "alert"; label: "541103" }
                    Box { variant: "panel"; label: "LIBRARY ACCESS" }
                    Box { variant: "highlight"; label: "SELECTED" }
                    Box { variant: "primary"; label: "PRIMARY" }
                }
            }

            Section {
                title: "BUTTON"
                note: "NORMAL · ACTIVE · PRIMARY · ALERT · DISABLED — HOVER AND PRESS ANY OF THEM"
                RowLayout {
                    spacing: Theme.px(20)
                    Button { label: "ENGAGE" }
                    Button { label: "ENGAGE"; active: true }
                    Button { label: "ENGAGE"; primary: true }
                    Button { label: "ENGAGE"; alert: true }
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

            Section {
                title: "BAR"
                note: "STANDARD FRAME BAR · CUSTOM SEGMENTS WITH STRETCH FILLER"
                Bar { Layout.fillWidth: true }
                Bar {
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
