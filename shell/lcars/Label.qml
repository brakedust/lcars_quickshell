import QtQuick

// LCARS text: Antonio, uppercase, medium weight.
Text {
    property int size: Theme.fontBody

    color: Theme.slate300
    font.family: Theme.fontFamily
    font.pixelSize: size
    font.weight: Font.Medium
    font.capitalization: Font.AllUppercase
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
