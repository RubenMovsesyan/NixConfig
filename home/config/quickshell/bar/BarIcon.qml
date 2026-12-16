// One icon on the bar: a Nerd Font glyph that runs `command` when clicked.
// The status icons (Bluetooth, network, volume, battery) are BarIcons with
// their `text` bound to the state they show.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

Text {
    id: icon

    property string command: ""   // shell command run on left click
    signal wheel(int steps)       // mouse wheel: +1 per notch up, -1 down

    font.family: Theme.font
    font.pixelSize: Theme.fontSize
    color: Theme.foreground
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Layout.fillHeight: true
    Layout.minimumWidth: 12       // waybar: min-width 12px

    MouseArea {
        anchors.fill: parent
        onClicked: if (icon.command !== "")
            Quickshell.execDetached(["sh", "-c", icon.command])
        onWheel: event => icon.wheel(event.angleDelta.y > 0 ? 1 : -1)
    }
}
