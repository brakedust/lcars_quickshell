import QtQuick

// LCARS text: Antonio, uppercase, medium weight.
//
// QML primer: this component *extends* the built-in `Text` type by making it the
// root object, so a `Label` accepts every Text property (text, color, font.*,
// horizontalAlignment, width, ...). It only adds `size` and sets LCARS defaults;
// any default can be overridden where the Label is used, e.g.
// `Label { text: "CPU"; size: Theme.fontValue; color: Theme.coral }`.
Text {
    // Pixel size of the font. A separate property so callers can write `size:` (shorter
    // than `font.pixelSize:`) and so the Theme font tokens read naturally.
    property int size: Theme.fontBody

    color: Theme.slate300
    font.family: Theme.fontFamily
    font.pixelSize: size
    font.weight: Font.Medium
    font.capitalization: Font.AllUppercase        // LCARS text is always upper case
    elide: Text.ElideRight                        // too long for its width: end with "…" (needs a width)
    verticalAlignment: Text.AlignVCenter          // centre vertically in the Label's height
}
