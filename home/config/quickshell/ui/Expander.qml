// A clickable line ("Hidden network…") that opens a small form below it:
// the form binds its `visible` to this one's `expanded`.

import QtQuick

Label {
    id: expander

    property bool expanded: false
    property string title

    text: (expanded ? "󰅀 " : "󰅂 ") + title
    opacity: 0.8

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: expander.expanded = !expander.expanded
    }
}
