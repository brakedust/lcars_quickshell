import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import qs.lcars
import qs.services

// Top-panel media group, one row: transport · now-playing · volume.
RowLayout {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasSink: sink !== null && sink.audio !== null
    readonly property int volumePct: hasSink ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: hasSink && sink.audio.muted

    readonly property var player: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++)
            if (list[i].isPlaying) return list[i];
        return list.length > 0 ? list[0] : null;
    }

    readonly property int step: 5
    readonly property int cellWidth: Theme.px(36)

    function changeVolume(deltaPct) {
        if (!hasSink) return;
        sink.audio.volume = Math.min(1, Math.max(0, sink.audio.volume + deltaPct / 100));
    }

    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    spacing: Theme.px(12)

    // Transport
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

    // Now playing
    Label {
        Layout.preferredWidth: Theme.px(200)
        Layout.maximumWidth: Theme.px(200)
        text: root.player && root.player.trackTitle ? root.player.trackTitle : "NOTHING PLAYING"
        color: Theme.coral
        size: Theme.fontBody
        elide: Text.ElideRight
    }

    // Volume: readout, then − / MUTE / +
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
