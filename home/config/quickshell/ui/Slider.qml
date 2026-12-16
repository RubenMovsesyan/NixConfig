// A horizontal slider: click or drag to set, mouse wheel to nudge.
// `value` shows the state (0..`to`); moving it emits moved(value) and leaves
// it to the owner to change things (like Toggle). Past `mark` (e.g. 100%
// when the volume can go to 150%) the fill turns warm.

import QtQuick
import qs

Item {
    id: slider

    property real value: 0
    property real to: 1
    property real mark: to            // where "over the top" starts
    property real step: 0.05          // per wheel notch
    property real level: -1           // optional live level drawn under the fill (0..to), -1: none
    signal moved(real value)

    implicitWidth: 160
    implicitHeight: 16
    opacity: enabled ? 1 : 0.4

    readonly property real fraction: Math.max(0, Math.min(1, value / to))

    function setFromX(x) {
        moved(Math.max(0, Math.min(to, x / track.width * to)));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surface

        // live level (e.g. microphone input)
        Rectangle {
            visible: slider.level >= 0
            height: parent.height
            radius: parent.radius
            width: parent.width * Math.max(0, Math.min(1, slider.level / slider.to))
            color: Theme.foreground
            opacity: 0.35
        }
        Rectangle {
            height: parent.height
            radius: parent.radius
            width: parent.width * slider.fraction
            color: slider.value > slider.mark + 0.001 ? Theme.warm : Theme.accent
        }
        // a tick at the mark, when there is room past it
        Rectangle {
            visible: slider.mark < slider.to
            x: parent.width * slider.mark / slider.to - 1
            width: 2
            height: parent.height + 4
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.foreground
            opacity: 0.5
        }
    }

    Rectangle {
        width: 12
        height: 12
        radius: 6
        anchors.verticalCenter: parent.verticalCenter
        x: track.width * slider.fraction - width / 2
        color: Theme.foreground
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => slider.setFromX(mouse.x)
        onPositionChanged: mouse => { if (pressed) slider.setFromX(mouse.x); }
        onWheel: wheel => slider.moved(Math.max(0, Math.min(slider.to,
            slider.value + (wheel.angleDelta.y > 0 ? slider.step : -slider.step))))
    }
}
