// While recording: a red dot and the time, left of the clock on every
// screen (the whole desktop is being recorded, or part of it). The pointer
// over it shows Pause / Resume and Stop; a click on the dot stops too.

import QtQuick
import QtQuick.Layouts
import qs
import qs.capture
import qs.ui

Rectangle {
    id: dot
    visible: Capture.recording
    implicitWidth: row.implicitWidth + 16
    implicitHeight: 20
    radius: 10
    color: Theme.surface
    border.color: Theme.red
    border.width: 1

    HoverHandler { id: hover }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Label {
            text: "●"
            color: Theme.red
            // Blinks while paused.
            opacity: Capture.paused ? blink.value : 1
            QtObject { id: blink; property real value: 1 }
            SequentialAnimation {
                running: Capture.paused
                loops: Animation.Infinite
                NumberAnimation { target: blink; property: "value"; to: 0.2; duration: 600 }
                NumberAnimation { target: blink; property: "value"; to: 1; duration: 600 }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Capture.stopRecording() }
        }
        Label { text: Capture.timeText(Capture.seconds) }

        // Pause / resume (gpu-screen-recorder only) and stop, on hover.
        Label {
            visible: hover.hovered && Capture.recorder === "gsr"
            text: Capture.paused ? "󰐊" : "󰏤"
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Capture.togglePause() }
        }
        Label {
            visible: hover.hovered
            text: "󰓛"
            color: Theme.red
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Capture.stopRecording() }
        }
    }
}
