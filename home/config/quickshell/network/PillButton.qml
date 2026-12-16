// A small rounded button with a text label.

import QtQuick
import qs

Rectangle {
    id: button

    property alias text: label.text
    property bool highlighted: false   // accent-colored (the main action)
    signal clicked()

    implicitWidth: label.implicitWidth + 16
    implicitHeight: label.implicitHeight + 6
    radius: height / 2
    color: highlighted ? Theme.accent : mouse.containsMouse ? Theme.surface : "transparent"
    border.color: highlighted ? Theme.accent : Theme.surface
    border.width: 1
    opacity: enabled ? 1 : 0.4

    Label {
        id: label
        anchors.centerIn: parent
        color: button.highlighted ? Theme.background : Theme.foreground
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
