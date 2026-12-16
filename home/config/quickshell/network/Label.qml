// Text in the theme's font and color.

import QtQuick
import qs

Text {
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
    color: Theme.foreground
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
