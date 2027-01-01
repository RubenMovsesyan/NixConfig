// The screen icon, right of the battery: opens the display popup
// (display/DisplayPanel.qml). A small mark: a cup while keep awake is on
// (the popup's switch), else a moon while night light is on. The tooltip
// says what keeps the screen awake: the switch, and apps asking to
// (Power.awakeApps: "Steam: Playing a game").

import QtQuick
import qs
import qs.display
import qs.power
import qs.ui

BarIcon {
    id: icon

    text: "\udb80\udf79"
    onClicked: panel.toggle()
    tooltip: ["Display"]
        .concat(Power.keepAwake ? ["\udb80\udd76 Keeping awake"] : [])
        .concat(Power.awakeApps.map(a => "\udb80\udd76 " + a.who + (a.why ? ": " + a.why : "")))
        .join("\n")
    showTooltip: !panel.open

    Label {
        visible: Power.keepAwake || Display.nightLight
        text: Power.keepAwake ? "\udb80\udd76" : "\udb81\udd94"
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
