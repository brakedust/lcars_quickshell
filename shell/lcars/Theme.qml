pragma Singleton

import Quickshell
import QtQuick
import qs.services

// LCARS design tokens: palette, metrics, fonts, motion.
// Metrics are base values (logical px at uiScale 1.0, from mockups/ver03);
// use the scaled properties, or px()/font() for one-off values.
//
// QML primer: `pragma Singleton` plus a `Singleton` root makes this a shared global:
// exactly one instance exists and every file that imports `qs.lcars` reads it as
// `Theme.something`, with no instantiation. Each `readonly property` below is a
// binding. They all depend on `uiScale`, so changing `uiScale` at runtime (shell.qml
// binds it to config.json) re-evaluates every metric and the whole UI rescales live.
Singleton {
    id: theme

    // ---- scale -----------------------------------------------------------
    // Global size multiplier (config.json `uiScale`). Writable, unlike the tokens below.
    property real uiScale: 1.0

    // Whole logical px (crisp edges), never below `min` (default 1) so tiny scales stay usable.
    function px(base: real, min: real): int {
        return Math.max(isNaN(min) ? 1 : min, Math.round(base * uiScale))
    }
    // Same for font pixel sizes, with a floor of 10 px.
    function font(base: real): int {
        return Math.max(10, Math.round(base * uiScale))
    }

    // ---- palette (sampled from the Picard-era reference) -----------------
    readonly property color slate900: "#2F3749"
    readonly property color slate700: "#52596E"
    readonly property color slate500: "#6D748C"
    readonly property color slate300: "#9EA5BA"
    readonly property color slate100: "#D2D5DF"
    readonly property color white: "#F3F4F7"
    readonly property color coral: "#FF977B"
    readonly property color blue: "#37A6D1"
    readonly property color blueDim: "#1A374E"
    readonly property color red: "#E7442A"
    readonly property color hairline: "#222835"
    readonly property color black: "#000000"

    // ---- metrics (scaled) -------------------------------------------------
    readonly property int rowHeight: px(40, 24)     // one row of controls in a panel: buttons, task boxes, pills
    readonly property int railGap: px(10, 4)       // rail → panel content
    readonly property int columnWidth: px(150, 80)          // the left column: left rail + left panel; also an elbow's vertical arm
    readonly property int gap: px(6, 2)                     // between segments, boxes and panels
    readonly property int elbowOuterRadius: px(32, 12)      // full-size elbow: outer corner radius
    readonly property int elbowInnerRadius: px(14, 6)       // full-size elbow: inner (concave) radius
    readonly property int elbowArm: px(72, 30)          // horizontal reach of an elbow beyond the column
    readonly property int railThickness: px(Config.railThickness, 1)  // every rail, on every edge (config: panel.railThickness)
    readonly property int railOuterRadius: px(20, 8)        // thin (hidden-panel) elbow radii
    readonly property int railInnerRadius: px(8, 4)
    // Space a rail reserves (rail + small gap), i.e. the exclusive zone of a hidden panel.
    readonly property int railZone: px(20, 10)
    // Exclusive zone of the left column in Full mode (column + gap to the hairline).
    readonly property int columnZone: columnWidth + px(10, 4)
    readonly property real borderWidth: Math.max(1, 1.5 * uiScale)   // outlines and hairlines; the only metric not rounded to whole px
    readonly property int leftRailWidth: railThickness   // the left rail, in every mode, and in overlays
    readonly property int readoutHeight: px(62, 36)      // one system-monitor panel
    readonly property int keypadCellWidth: px(58, 30)
    readonly property int keypadCellHeight: px(28, 18)   // also the AUTOHIDE button height
    readonly property int meterCellWidth: px(9, 4)       // Gauge cells
    readonly property int meterCellHeight: px(10, 4)
    readonly property int meterCellGap: px(3, 1)
    readonly property int labelPadding: px(8, 4)         // inset of text inside boxes and panels
    readonly property int hairlineRadius: px(12, 4)
    // Height of a frame edge: rail + gap + panel row + gap to the hairline.
    readonly property int frameEdgeHeight: railThickness + railGap + rowHeight + px(8, 2)

    // ---- fonts ------------------------------------------------------------
    // Antonio is the LCARS UI font and must be installed on the system.
    readonly property string fontFamily: "Antonio"
    readonly property string monoFamily: "DejaVu Sans Mono"   // terminal (planned)
    // Size ladder, smallest to largest: codes · row labels · body · buttons/tasks ·
    // readout values · clock/stardate · launcher search.
    readonly property int fontMicro: font(Config.fontMicro)
    readonly property int fontLabel: font(Config.fontLabel)
    readonly property int fontBody: font(Config.fontBody)
    readonly property int fontItem: font(Config.fontItem)
    readonly property int fontValue: font(Config.fontValue)
    readonly property int fontHeadline: font(Config.fontHeadline)
    readonly property int fontDisplay: font(Config.fontDisplay)

    // ---- motion -------------------------------------------------------------
    // Durations in milliseconds. The hide animation's per-part duration is Config.retractMs
    // (autohide.retractMs); the left column and the top/bottom edges run one after the other.
    // `easing` holds an Easing enum value (an int); use it as `easing.type: Theme.easing`.
    readonly property int animFast: 150     // hover and colour changes
    readonly property int animNormal: 220   // panels and peeked applets sliding
    readonly property int easing: Easing.OutCubic
}
