import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Media applet of the primary screen's top panel (placed in an Applet by Frame.qml), one row:
// transport buttons (previous / play-pause / next) · now-playing title · volume readout with
// − / MUTE / + buttons. The root is a RowLayout, so the three groups are laid out left to right.
//
// Sources: MPRIS (any media player that exposes it on D-Bus) for transport and title, and
// PipeWire's default audio sink for volume. Buttons are disabled (not hidden) when there is
// no player / no sink.
RowLayout {
    id: root

    // PipeWire's default output device, or null. `sink.audio` is only non-null for nodes that
    // carry audio controls (volume 0..1, muted), hence the extra check before using it.
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasSink: sink !== null && sink.audio !== null
    readonly property int volumePct: hasSink ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: hasSink && sink.audio.muted

    // The player to control: the first one that is playing, else the first one, else null.
    // A multi-statement binding is a JS block that returns the value; it re-runs when
    // the player list or any player's `isPlaying` changes.
    readonly property var player: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++)
            if (list[i].isPlaying) return list[i];
        return list.length > 0 ? list[0] : null;
    }

    // Volume change per click, in percent points; width of the small square-ish buttons.
    readonly property int step: 5
    readonly property int cellWidth: Theme.px(36)

    // Plain JS function: relative change in percent points, clamped to 0..1.
    function changeVolume(deltaPct) {
        if (!hasSink) return;
        sink.audio.volume = Math.min(1, Math.max(0, sink.audio.volume + deltaPct / 100));
    }

    // PipeWire nodes only report live volume/mute values while something "tracks" (binds)
    // them; without this the `audio` properties would stay stale.
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    spacing: Theme.px(12)

    // Transport. `enabled` greys a button out and stops clicks, which is why the handlers
    // below may call `root.player` methods without a null check. `cornerRadius` is the
    // user-configurable panel.buttonRadius (logical px, scaled; min 0 = square corners).
    RowLayout {
        spacing: 0
        Button {
            implicitWidth: root.cellWidth
            label: "<<"
            enabled: root.player !== null && root.player.canGoPrevious
            cornerRadius: Theme.px(Config.panelButtonRadius, 0)
            onClicked: root.player.previous()
        }
        Button {
            implicitWidth: root.cellWidth
            label: root.player && root.player.isPlaying ? "||" : ">"
            enabled: root.player !== null && root.player.canTogglePlaying
            cornerRadius: Theme.px(Config.panelButtonRadius, 0)
            onClicked: root.player.togglePlaying()
        }
        Button {
            implicitWidth: root.cellWidth
            label: ">>"
            enabled: root.player !== null && root.player.canGoNext
            cornerRadius: Theme.px(Config.panelButtonRadius, 0)
            onClicked: root.player.next()
        }
    }

    // Now playing. A fixed width (preferred = maximum) keeps the rest of the panel from
    // shifting with the track title; longer titles are cut off with "…" (`elide`).
    Label {
        Layout.preferredWidth: Theme.px(200)
        Layout.maximumWidth: Theme.px(200)
        text: root.player && root.player.trackTitle ? root.player.trackTitle : "NOTHING PLAYING"
        color: Theme.coral
        size: Theme.fontBody
        elide: Text.ElideRight
    }

    // Volume: readout (percent, "--" without a sink), then − / MUTE / +. MUTE lights red
    // (`active`) while muted.
    RowLayout {
        spacing: Theme.px(8)
        Label { text: "VOL"; color: Theme.blue; size: Theme.fontLabel }
        Label {
            text: root.hasSink ? root.volumePct : "--"
            color: Theme.coral
            size: Theme.fontValue
        }
        RowLayout {
            spacing: 0
            Button {
                implicitWidth: root.cellWidth
                label: "-"
                enabled: root.hasSink
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                onClicked: root.changeVolume(-root.step)
            }
            Button {
                implicitWidth: Theme.px(64)
                label: "MUTE"
                enabled: root.hasSink
                active: root.muted
                activeColor: Theme.red
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                onClicked: root.sink.audio.muted = !root.sink.audio.muted
            }
            Button {
                implicitWidth: root.cellWidth
                label: "+"
                enabled: root.hasSink
                cornerRadius: Theme.px(Config.panelButtonRadius, 0)
                onClicked: root.changeVolume(root.step)
            }
        }
    }
}
