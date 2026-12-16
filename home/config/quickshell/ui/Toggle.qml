// An on/off switch. `checked` shows the state; clicking emits toggled(on)
// with the wished-for state and leaves it to the owner to change things.

import QtQuick
import qs

Rectangle {
    id: toggle

    property bool checked: false
    signal toggled(bool on)

    implicitWidth: 30
    implicitHeight: 16
    radius: height / 2
    color: checked ? Theme.accent : Theme.surface
    border.color: checked ? Theme.accent : Theme.foreground
    border.width: 1
    opacity: enabled ? 1 : 0.4

    Rectangle {
        width: parent.height - 6
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: toggle.checked ? parent.width - width - 3 : 3
        color: toggle.checked ? Theme.background : Theme.foreground
        Behavior on x { NumberAnimation { duration: 120 } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.toggled(!toggle.checked)
    }
}
