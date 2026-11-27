pragma Singleton

import Quickshell
import QtQuick

// LCARS design tokens: palette, metrics, fonts, motion.
// Metrics are base values (logical px at uiScale 1.0, from mockups/ver03);
// use the scaled properties, or px()/font() for one-off values.
Singleton {
    id: theme

    // ---- scale -----------------------------------------------------------
    property real uiScale: 1.0

    // Whole logical px (crisp edges), never below `min`.
    function px(base: real, min: real): int {
        return Math.max(isNaN(min) ? 1 : min, Math.round(base * uiScale))
    }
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
    readonly property int appletMargin: px(8, 3)    // applet content → its rail segment edge
    readonly property int rowHeight: px(40, 24)
    readonly property int railGap: px(10, 4)       // rail → panel content
    readonly property int columnWidth: px(150, 80)
    readonly property int gap: px(6, 2)
    readonly property int elbowOuterRadius: px(32, 12)
    readonly property int elbowInnerRadius: px(14, 6)
    readonly property int elbowArm: px(72, 30)          // horizontal reach of an elbow beyond the column
    readonly property int railThickness: px(14, 8)  // every rail, on every edge
    readonly property int railOuterRadius: px(20, 8)
    readonly property int railInnerRadius: px(8, 4)
    // Space a rail reserves (rail + small gap), i.e. the exclusive zone in Rails mode.
    readonly property int railZone: px(20, 10)
    // Exclusive zone of the left column in Full mode (column + gap to the hairline).
    readonly property int columnZone: columnWidth + px(10, 4)
    readonly property real borderWidth: Math.max(1, 1.5 * uiScale)
    readonly property int leftRailWidth: px(12, 6)   // left rail segments in the full left column and overlays
    readonly property int readoutHeight: px(62, 36)
    readonly property int keypadCellWidth: px(58, 30)
    readonly property int keypadCellHeight: px(28, 18)
    // Top of the AUTOHIDE button in the left column (below the monitors applet
    // holding `n` monitors); the Rails-mode blue block sits at the same height.
    // Keep in sync with LeftColumn.
    function autohideY(n: int): int { return n > 0 ? (n + 1) * gap + n * readoutHeight + 2 * appletMargin : gap }
    readonly property int meterCellWidth: px(9, 4)
    readonly property int meterCellHeight: px(10, 4)
    readonly property int meterCellGap: px(3, 1)
    readonly property int labelPadding: px(8, 4)
    readonly property int hairlineRadius: px(12, 4)
    // Height of a frame edge: rail + gap + panel row + gap to the hairline.
    readonly property int frameEdgeHeight: railThickness + railGap + rowHeight + px(8, 2)

    // ---- fonts ------------------------------------------------------------
    readonly property string fontFamily: "Antonio"
    readonly property string monoFamily: "DejaVu Sans Mono"
    readonly property int fontMicro: font(11)
    readonly property int fontLabel: font(12)
    readonly property int fontBody: font(16)
    readonly property int fontItem: font(18)
    readonly property int fontValue: font(22)
    readonly property int fontHeadline: font(26)
    readonly property int fontDisplay: font(40)

    // ---- motion -------------------------------------------------------------
    readonly property int animFast: 150
    readonly property int animNormal: 220
    readonly property int animRetract: 340
    readonly property int easing: Easing.OutCubic
}
