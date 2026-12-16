// One icon on the bar: a Nerd Font glyph that runs `command` when clicked.
// The status icons (Bluetooth, network, volume, battery) are BarIcons with
// their `text` bound to the state they show. Set `tooltip` (plain text) or
// `tooltipItem` (a layout of your own) to show it while the mouse is over
// the icon.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

Text {
    id: icon

    property string command: ""   // shell command run on left click
    property string tooltip: ""   // shown on hover (empty: no tooltip)
    property Component tooltipItem: null   // or this, instead of the text
    property bool showTooltip: true   // e.g. hidden while a popup is open
    readonly property bool hovered: mouse.containsMouse
    signal clicked()              // left click (after `command`, if any)
    signal rightClicked()
    signal wheel(int steps)       // mouse wheel: +1 per notch up, -1 down

    font.family: Theme.font
    font.pixelSize: Theme.fontSize
    color: Theme.foreground
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Layout.fillHeight: true
    Layout.minimumWidth: 12       // waybar: min-width 12px

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton) { icon.rightClicked(); return; }
            if (icon.command !== "")
                Quickshell.execDetached(["sh", "-c", icon.command]);
            icon.clicked();
        }
        onWheel: event => icon.wheel(event.angleDelta.y > 0 ? 1 : -1)
    }

    // The tooltip: a small window just below the bar, centered on the icon.
    // (A PopupWindow is placed relative to an item of another window.)
    PopupWindow {
        visible: (icon.tooltip !== "" || icon.tooltipItem !== null) && icon.showTooltip && hoverDelay.done
        color: "transparent"
        implicitWidth: tip.implicitWidth + 2 * tipPadding
        implicitHeight: tip.implicitHeight + 2 * tipPadding
        readonly property int tipPadding: icon.tooltipItem ? 12 : 6

        anchor.item: icon
        anchor.rect.x: icon.width / 2
        anchor.rect.y: icon.height + 4
        anchor.rect.width: 1
        anchor.rect.height: 1
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom
        anchor.adjustment: PopupAdjustment.Slide   // stay on screen

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            Loader {
                id: tip
                anchors.centerIn: parent
                sourceComponent: icon.tooltipItem ?? plainTip
            }
            Component {
                id: plainTip
                Text {
                    text: icon.tooltip
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    color: Theme.foreground
                    lineHeight: 1.15
                }
            }
        }
    }

    // Wait a moment before showing it, so it doesn't flash while the
    // mouse passes over.
    Timer {
        id: hoverDelay
        property bool done: false
        interval: 400
        running: icon.hovered && !done
        onTriggered: done = true
    }
    onHoveredChanged: if (!hovered) hoverDelay.done = false
}
