// The screen icon, right of the battery: opens the display popup
// (display/DisplayPanel.qml). A small moon while night light is on.

import QtQuick
import qs
import qs.display
import qs.ui

BarIcon {
    id: icon

    text: "󰍹"
    onClicked: panel.toggle()
    tooltip: "Display"
    showTooltip: !panel.open

    Label {
        visible: Display.nightLight
        text: "󰖔"
        font.pixelSize: Theme.fontSize - 2
        color: Theme.accent
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: -9
        anchors.topMargin: 1
    }

    DisplayPanel {
        id: panel
        anchorItem: icon
    }
}
