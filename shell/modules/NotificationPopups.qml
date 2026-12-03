import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Notification popups: a stack of up to four LCARS cards (elbow header with the
// app name, summary, body, action buttons, received time) in the top-right
// corner of the primary screen's application area, newest first
// (mockups/ver03/desktop-frame.svg; "Notifications" in PLAN.md).
//
// Where it is used: shell.qml creates one instance with
// `NotificationPopups { screen: root.primaryScreen }`. It has no inputs of its
// own: the cards are the `Notifications.list` service property. Referencing
// that singleton here is also what starts the D-Bus notification server
// (services/Notifications.qml), so the file must stay instantiated even when
// no popup is showing.
//
// Behaviour:
//   - The window is only visible while there is at least one card.
//   - Click a card to dismiss it; action buttons call the app back instead.
//   - Hovering a card pauses its expiry (`Notifications.hold`); the service,
//     not this file, owns the timers and received times.
//   - Critical notifications are drawn red and never expire by themselves.
//
// Gotcha: `cards` is a brand new JS array every time the list changes, and a
// Repeater over such an array re-creates *all* its delegates. Cards therefore
// must not hold state of their own (timers, timestamps); it is kept in the
// service, keyed by notification id.
//
// QML basics used here (explained once, in this header):
//   - `import qs.lcars` / `qs.services` import this repo's own QML directories:
//     `Elbow`, `Pill`, `Button`, `Label` are LCARS components; `Theme` and
//     `Notifications` are singletons (one shared instance, no need to create it).
//   - `id: x` names an object so other code can refer to it.
//   - A property assigned an expression is a binding, re-evaluated automatically
//     whenever anything it reads changes. `readonly property` is set only by its
//     own binding; `required property` must be supplied by the creator (here the
//     Repeater fills `modelData`, the current model item, into each delegate).
//   - `onClicked: ...`-style handlers run when a signal (event) fires.
//   - `Layout.fillWidth` is an attached property: a layout (ColumnLayout,
//     RowLayout) adds it to its children to control how they share space.
//   - PanelWindow (Quickshell) is a Wayland layer-shell surface placed by the
//     compositor relative to screen edges: `anchors` choose the edges,
//     `margins` the distance from them, `exclusiveZone` the space reserved for
//     other windows (0 = none), WlrLayershell.layer the stacking layer and
//     `namespace` a name the compositor can match rules against.
//
// exclusiveZone 0 + top/right anchors: the surface reserves no space and KWin
// places it inside the work area, i.e. below the top frame edge.
PanelWindow {
    id: root

    readonly property int maxCards: 4
    readonly property var cards: Notifications.popupList.slice(-maxCards).reverse()   // newest first

    anchors { top: true; right: true }
    margins { top: Theme.px(16); right: Theme.px(16) }
    implicitWidth: Theme.px(420)
    // The window is exactly as tall as the stack of cards (never 0: a
    // zero-sized surface is not allowed).
    implicitHeight: Math.max(1, stack.implicitHeight)
    exclusiveZone: 0
    color: "transparent"
    visible: cards.length > 0
    // Input region: only the stack itself receives mouse events; the rest of
    // the window is click-through to whatever is underneath.
    mask: Region { item: stack }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-notifications"

    ColumnLayout {
        id: stack
        width: parent.width
        spacing: Theme.gap * 2

        Repeater {
            model: root.cards
            delegate: NotificationCard {
                required property var modelData
                notification: modelData
                Layout.fillWidth: true
            }
        }
    }

    // `component Name: Type { ... }` declares a reusable type local to this file
    // (an "inline component"), used above as the Repeater's delegate. Its
    // properties are its inputs: here the Notification object to display.
    component NotificationCard: Item {
        id: card

        // Quickshell's Notification object (appName, summary, body, urgency,
        // actions, dismiss(), ...). Null-checked below for safety.
        property Notification notification
        readonly property bool critical: notification && notification.urgency === NotificationUrgency.Critical
        readonly property bool pillStyle: Config.notificationStyle === "pill"
        // Colour of the elbow and header rail.
        readonly property color accent: critical ? Theme.red : Theme.slate500

        // Body column's height plus its 28 px top offset (+ 2 px bottom margin).
        implicitHeight: body.implicitHeight + Theme.px(30)

        // Background (only under the text area, not the elbow): starts 12 px in
        // (right of the elbow's arm) and 20 px down (below the header rail), and
        // is 88% opaque so the wallpaper faintly shows through.
        Rectangle {
            x: Theme.px(12); y: Theme.px(20)
            width: parent.width - x; height: parent.height - y
            color: Theme.black
            opacity: 0.88
            visible: !card.pillStyle
        }
        Rectangle {
            anchors.fill: parent
            color: Theme.black
            opacity: 0.96
            visible: card.pillStyle
        }
        Hairline {
            anchors.fill: parent
            topCorner: true
            bottomCorner: true
            color: card.critical ? Theme.red : Theme.blue
            visible: card.pillStyle
        }

        // Header, left to right: elbow (a vertical arm 12 px wide down the card's
        // left side and a 20 px tall bar across the top, 200 px long) carrying the
        // app name; then a rail piece to near the right edge; then a round cap.
        // (Mockup: notification popup.)
        Elbow {
            corner: "topLeft"
            color: card.accent
            columnWidth: Theme.px(12)
            armThickness: Theme.px(20)
            outerRadius: Theme.px(12)
            innerRadius: Theme.px(6)
            width: Theme.px(200)
            height: parent.height
            visible: !card.pillStyle
        }
        // App name, right-aligned inside the elbow's top bar (black on accent).
        Label {
            x: Theme.px(16); y: 0
            width: Theme.px(178)
            height: Theme.px(20)
            text: card.notification ? (card.notification.appName || "SYSTEM") : ""
            horizontalAlignment: Text.AlignRight
            color: Theme.black
            size: Theme.fontLabel
            font.weight: Font.DemiBold
            visible: !card.pillStyle
        }
        // Rest of the header rail: from just after the elbow to 40 px short of the
        // right edge, where the end cap (Pill) takes over.
        Rectangle {
            x: Theme.px(206); width: parent.width - x - Theme.px(40)
            height: Theme.px(20)
            color: card.critical ? Theme.red : Theme.slate300
            visible: !card.pillStyle
        }
        Pill {
            x: parent.width - width; width: Theme.px(34); height: Theme.px(20)
            rightCap: true
            color: Theme.slate700
            visible: !card.pillStyle
        }
        Pill {
            x: Theme.px(8); y: 0
            width: Theme.px(200); height: Theme.px(20)
            leftCap: true
            rightCap: true
            label: card.notification ? (card.notification.appName || "SYSTEM") : ""
            labelSize: Theme.fontLabel
            labelColor: Theme.black
            color: card.critical ? Theme.red : Theme.blue
            visible: card.pillStyle
        }

        // Text content under the header; `visible: text !== ""` hides an empty
        // summary/body so it takes no space in the layout.
        ColumnLayout {
            id: body
            x: card.pillStyle ? Theme.px(14) : Theme.px(28)
            y: Theme.px(28)
            width: parent.width - x - Theme.px(14)
            spacing: Theme.px(4)

            Label {
                Layout.fillWidth: true
                text: card.notification ? card.notification.summary : ""
                color: card.critical ? Theme.red : Theme.coral
                size: Theme.fontHeadline
                visible: text !== ""
            }
            // Body is plain text (the server declares no markup support), wrapped
            // and cut off with "…" after five lines.
            Text {
                Layout.fillWidth: true
                text: card.notification ? card.notification.body : ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 5
                elide: Text.ElideRight
                color: Theme.slate300
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                visible: text !== ""
            }
            // Action buttons, only when the app supplied actions. Each delegate
            // gets a NotificationAction as `modelData`; invoke() sends it back to
            // the app over D-Bus. An action with no text is labelled OPEN.
            RowLayout {
                visible: card.notification && card.notification.actions.length > 0
                spacing: Theme.gap
                Repeater {
                    model: card.notification ? card.notification.actions : []
                    delegate: Button {
                        required property NotificationAction modelData
                        label: modelData.text || "OPEN"
                        labelSize: Theme.fontBody
                        implicitHeight: Theme.keypadCellHeight
                        implicitWidth: Theme.px(110)
                        onClicked: modelData.invoke()
                    }
                }
            }
            // Arrival time is read from the service (see the gotcha above).
            Label {
                text: card.notification ? Qt.formatDateTime(Notifications.receivedAt(card.notification.id), "HH:mm:ss") + " · CLICK TO DISMISS" : ""
                color: Theme.slate700
                size: Theme.fontMicro
            }
        }

        // Click anywhere (except action buttons, which sit above) to dismiss.
        // `z: -1` puts this behind its siblings so their own mouse handling (the
        // buttons) wins; clicks elsewhere fall through to it. While the pointer is
        // over the card the service is told to hold (pause) the expiry timer.
        MouseArea {
            id: hover
            z: -1
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: if (card.notification) Notifications.hold(card.notification.id, containsMouse)
            onClicked: if (card.notification) card.notification.dismiss()
        }
    }
}
