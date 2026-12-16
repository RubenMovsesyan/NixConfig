// A one-line text box. With `password: true` the text is hidden, and an
// eye icon shows or hides it. Enter emits accepted().

import QtQuick
import qs

Rectangle {
    id: field

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    property bool reveal: false
    signal accepted()

    function focusInput() { input.forceActiveFocus(); }

    implicitHeight: input.implicitHeight + 10
    radius: 4
    color: Theme.surface
    border.color: input.activeFocus ? Theme.accent : Theme.surface
    border.width: 1

    TextInput {
        id: input
        anchors.left: parent.left
        anchors.right: eye.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 8
        anchors.rightMargin: 6
        clip: true
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        color: Theme.foreground
        selectionColor: Theme.accent
        selectedTextColor: Theme.background
        echoMode: field.password && !field.reveal ? TextInput.Password : TextInput.Normal
        onAccepted: field.accepted()

        Label {
            anchors.fill: parent
            text: field.placeholder
            opacity: 0.5
            visible: input.text === ""
        }
    }

    Label {
        id: eye
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        visible: field.password
        width: visible ? implicitWidth : 0
        text: field.reveal ? "󰈈" : "󰈉"
        opacity: 0.7
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: field.reveal = !field.reveal
        }
    }
}
