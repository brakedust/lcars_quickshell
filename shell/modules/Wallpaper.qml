import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.lcars
import qs.services

// Wallpaper for one screen: a space-telescope image from the prescaled cache
// (wallpapers/prescale.sh), cross-faded on rotation, with its CC BY 4.0
// credit as a dim readout in the bottom-right of the application area.
// Falls back to a procedural starfield shader if no image is available.
PanelWindow {
    id: root

    required property ShellScreen modelData
    property int screenIndex: 0

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore           // cover the whole screen, under the frame
    color: Theme.black
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "lcars-wallpaper"

    readonly property string dir: Config.cacheDir + "/wallpapers"
    readonly property real aspect: modelData.width / Math.max(1, modelData.height)

    FileView {
        id: manifestFile
        path: root.dir + "/wallpapers.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        JsonAdapter { id: manifest; property var images: [] }
    }

    // Images whose shape suits this screen (avoid e.g. portrait on 21:9).
    readonly property var candidates: {
        const fit = manifest.images.filter(i => {
            const r = (i.size[0] / i.size[1]) / aspect
            return r >= 0.5 && r <= 2.2
        })
        return fit.length ? fit : manifest.images
    }

    // Minutes since epoch, refreshed every minute; drives rotation.
    property int minute: Math.floor(Date.now() / 60000)
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.minute = Math.floor(Date.now() / 60000) }

    readonly property var current: {
        const byId = id => manifest.images.find(i => i.id === id)
        const pinned = Config.screenValue(modelData.name, "wallpaper", "")
        if (pinned) return byId(pinned) ?? null
        if (Config.wallpaperMode === "starfield" || candidates.length === 0) return null
        if (Config.wallpaperMode === "fixed" && Config.wallpaperFixed) return byId(Config.wallpaperFixed) ?? null
        const slot = Math.floor(minute / Config.wallpaperIntervalMin) + screenIndex
        return candidates[slot % candidates.length]
    }
    readonly property string wantedSource: current ? "file://" + dir + "/" + current.file : ""

    // ---- cross-fade between two Image layers ------------------------------
    property Image front: imageA
    readonly property Image back: front === imageA ? imageB : imageA

    onWantedSourceChanged: {
        if (wantedSource === front.source.toString()) return
        back.source = wantedSource
    }

    function onBackReady(img: Image): void {
        if (img !== back || img.source.toString() !== wantedSource) return
        img.opacity = 0
        img.z = 2
        front.z = 1
        fade.target = img
        fade.restart()
    }

    NumberAnimation {
        id: fade
        property: "opacity"; from: 0; to: 1; duration: 1500; easing.type: Easing.InOutQuad
        onFinished: {
            const old = root.front
            root.front = fade.target
            old.source = ""
        }
    }

    component Wall: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        // Decode at screen size (Qt scales to cover with PreserveAspectCrop).
        sourceSize.width: root.modelData.width * root.modelData.devicePixelRatio
        sourceSize.height: root.modelData.height * root.modelData.devicePixelRatio
        onStatusChanged: if (status === Image.Ready) root.onBackReady(this)
    }
    Wall { id: imageA }
    Wall { id: imageB }

    ShaderEffect {
        anchors.fill: parent
        visible: root.front.status !== Image.Ready && root.back.status !== Image.Ready
        property vector2d resolution: Qt.vector2d(width, height)
        property real seed: 3.0 + root.screenIndex
        fragmentShader: Qt.resolvedUrl("../shaders/starfield.frag.qsb")
    }

    // ---- credit readout (license requirement: visible, not dissociated) ----
    readonly property int bottomZone: Config.frameMode === "full" ? Theme.frameEdgeHeight
                                    : Config.frameMode === "rails" ? Theme.railZone : 0
    Column {
        z: 3
        visible: root.current !== null && root.front.status === Image.Ready
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.px(20); bottomMargin: root.bottomZone + Theme.px(12) }
        spacing: 0
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
        Label {
            anchors.right: parent.right
            text: root.current ? root.current.shortTitle : ""
            color: Theme.slate500
            size: Theme.fontBody
        }
        Label {
            anchors.right: parent.right
            text: root.current ? "IMAGE: " + root.current.credit + " · CC BY 4.0" : ""
            color: Theme.slate700
            size: Theme.fontLabel
        }
    }
}
