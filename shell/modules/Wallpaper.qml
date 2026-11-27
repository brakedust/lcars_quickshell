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
// (PLAN.md → Backgrounds.)
//
// Where it is used: shell.qml instantiates one per screen,
//   Variants { model: Quickshell.screens; Wallpaper { screenIndex: ... } }
// A `Variants` creates one copy of its child for every element of `model` and
// sets that element as the child's `modelData` property (here the ShellScreen).
// `screenIndex` is the screen's position in Quickshell.screens.
//
// Inputs and data sources:
//   - the manifest `<cacheDir>/wallpapers/wallpapers.json` (copied there by
//     prescale.sh together with screen-sized JPEGs; watched, so it reloads live),
//     each image having id, file, size [w, h], shortTitle and credit;
//   - Config: `screens.<output>.wallpaper` (pin one image id to this output),
//     `wallpaper.mode` (rotate | fixed | starfield), `wallpaper.intervalMin`,
//     `wallpaper.fixed`; and `Config.frameMode` for the credit position.
//
// Choosing the image (`current`), in priority order: a per-screen pin; starfield
// mode or an empty manifest (no image); fixed mode; otherwise rotation, where
// the pick advances every intervalMin minutes and each screen is offset by its
// index so neighbouring screens show different images.
//
// How the pieces fit:
//   - The window is a PanelWindow (Quickshell: a Wayland layer-shell surface) on
//     the Background layer, the lowest one, covering the whole screen and ignoring
//     exclusive zones. The LCARS frame windows sit above it and hide its edges,
//     so the visible wallpaper is the application area.
//   - Two Image layers (A and B) implement the cross-fade; see below.
//   - A ShaderEffect starfield shows when no image is loaded.
//   - The credit readout is mandatory (the licence requires the credit to be
//     shown clearly and not separated from the image); it sits above the frame's
//     bottom edge and follows it when the frame mode changes.
//
// QML basics used here (explained once, in this header): a property assigned
// an expression is a *binding*, re-evaluated automatically whenever anything it
// reads changes; `readonly property` is set only by its own binding; `required
// property` must be supplied by whoever creates the object; `id: x` names an
// object so other code can refer to it; `onXChanged: ...` handlers run when
// property X changes; `anchors` pin an item's edges to its parent's; functions
// are plain JavaScript (`a ?? b` means "a unless null/undefined").
PanelWindow {
    id: root

    required property ShellScreen modelData
    property int screenIndex: 0

    screen: modelData
    // Anchored to all four edges = screen-sized. ExclusionMode.Ignore stops the
    // compositor from shrinking the surface to fit other windows' exclusive zones.
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore           // cover the whole screen, under the frame
    color: Theme.black
    // WlrLayer.Background is below every normal window; the namespace is a name
    // the compositor can use to match rules against this surface.
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "lcars-wallpaper"

    readonly property string dir: Config.cacheDir + "/wallpapers"
    readonly property real aspect: modelData.width / Math.max(1, modelData.height)

    // FileView reads a file; JsonAdapter parses it into properties (`images`).
    // watchChanges + reload() re-reads the manifest when prescale.sh rewrites it.
    FileView {
        id: manifestFile
        path: root.dir + "/wallpapers.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        JsonAdapter { id: manifest; property var images: [] }
    }

    // Images whose shape suits this screen (avoid e.g. portrait on 21:9):
    // the image's aspect ratio may be between 0.5x and 2.2x the screen's.
    // If none qualify, every image is allowed rather than showing nothing.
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

    // The manifest entry to show, or null for the starfield. As a binding it
    // is recomputed whenever the manifest, the config, `minute` or the screen
    // changes, so config edits and rotation need no extra code.
    readonly property var current: {
        const byId = id => manifest.images.find(i => i.id === id)
        const pinned = Config.screenValue(modelData.name, "wallpaper", "")
        if (pinned) return byId(pinned) ?? null
        if (Config.wallpaperMode === "starfield" || candidates.length === 0) return null
        if (Config.wallpaperMode === "fixed" && Config.wallpaperFixed) return byId(Config.wallpaperFixed) ?? null
        // Rotation: which interval slot we are in, offset per screen.
        const slot = Math.floor(minute / Config.wallpaperIntervalMin) + screenIndex
        return candidates[slot % candidates.length]
    }
    readonly property string wantedSource: current ? "file://" + dir + "/" + current.file : ""

    // ---- cross-fade between two Image layers ------------------------------
    // `front` is the layer currently on show, `back` the idle one. A new image
    // is loaded into `back`, faded in over `front`, and then the roles swap:
    //   1. wantedSource changes -> load it into `back` (asynchronously).
    //   2. When `back` reports Ready, onBackReady() puts it on top (z), makes it
    //      transparent and starts `fade`, which animates opacity 0 -> 1.
    //   3. When the fade ends, `back` becomes `front` and the old layer's source
    //      is cleared so its decoded pixels are freed.
    // Nothing clears `front` if wantedSource becomes empty (starfield or an
    // unknown id), so the previous image stays until the shell reloads.
    property Image front: imageA
    readonly property Image back: front === imageA ? imageB : imageA

    onWantedSourceChanged: {
        if (wantedSource === front.source.toString()) return
        back.source = wantedSource
    }

    // Called by a layer when its status becomes Ready. Ignores layers that are not
    // `back`, and stale loads whose source is no longer the wanted one.
    function onBackReady(img: Image): void {
        if (img !== back || img.source.toString() !== wantedSource) return
        img.opacity = 0
        img.z = 2
        front.z = 1
        fade.target = img
        fade.restart()
    }

    // One NumberAnimation reused for every fade; its `target` is set per fade.
    // It is not tied to a property binding, so it runs only when restart()ed.
    NumberAnimation {
        id: fade
        property: "opacity"; from: 0; to: 1; duration: 1500; easing.type: Easing.InOutQuad
        onFinished: {
            const old = root.front
            root.front = fade.target
            old.source = ""
        }
    }

    // `component Wall: Image` declares a local reusable type (an inline
    // component); the two layers below are instances of it.
    component Wall: Image {
        anchors.fill: parent
        // PreserveAspectCrop = scale to cover the screen and crop the overflow
        // (no letterboxing, no distortion).
        fillMode: Image.PreserveAspectCrop
        // Decode in a background thread so the shell does not stall; cache: false
        // keeps these large pictures out of Qt's shared pixmap cache.
        asynchronous: true
        cache: false
        // Decode at screen size (Qt scales to cover with PreserveAspectCrop).
        // devicePixelRatio converts logical to physical pixels on scaled outputs.
        sourceSize.width: root.modelData.width * root.modelData.devicePixelRatio
        sourceSize.height: root.modelData.height * root.modelData.devicePixelRatio
        // `this` is the Image that fired the handler.
        onStatusChanged: if (status === Image.Ready) root.onBackReady(this)
    }
    Wall { id: imageA }
    Wall { id: imageB }

    // Fallback background. A ShaderEffect runs a GPU fragment shader over its
    // area; the compiled shader (.qsb, built from starfield.frag by
    // scripts/build-shaders.sh) draws hash-placed stars and faint nebula glows.
    // Its extra properties `resolution` and `seed` are handed to the shader
    // as uniforms of the same name. `seed` differs per screen so the starfields
    // are not identical. Shown only while neither image layer has loaded.
    ShaderEffect {
        anchors.fill: parent
        visible: root.front.status !== Image.Ready && root.back.status !== Image.Ready
        property vector2d resolution: Qt.vector2d(width, height)
        property real seed: 3.0 + root.screenIndex
        fragmentShader: Qt.resolvedUrl("../shaders/starfield.frag.qsb")
    }

    // ---- credit readout (license requirement: visible, not dissociated) ----
    // Height the frame's bottom edge occupies in the current frame mode (full
    // panel row, rails only, or nothing when hidden). The readout is lifted by
    // this much so it sits in the application area instead of under the frame.
    readonly property int bottomZone: Config.frameMode === "full" ? Theme.frameEdgeHeight
                                    : Config.frameMode === "rails" ? Theme.railZone : 0
    // Drawn above both image layers (z 1-2) while an image is shown. The text
    // follows `current`, so it changes at once while the image itself cross-fades.
    Column {
        z: 3
        visible: root.current !== null && root.front.status === Image.Ready
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.px(20); bottomMargin: root.bottomZone + Theme.px(12) }
        spacing: 0
        // Slide to the new position when the frame mode (and so bottomZone)
        // changes; `anchors.bottomMargin` is a grouped property, hence this syntax.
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
