// S6: does Quickshell live-reload when the config is reached through a symlink?
import Quickshell
import QtQuick

ShellRoot {
    FloatingWindow {
        implicitWidth: 360
        implicitHeight: 80
        color: "black"
        Text {
            anchors.centerIn: parent
            text: "S6 VERSION 15"
            color: "#FF977B"
            font.family: "Antonio"
            font.pixelSize: 32
        }
        Component.onCompleted: console.info("S6 loaded: VERSION 15")
    }
}
