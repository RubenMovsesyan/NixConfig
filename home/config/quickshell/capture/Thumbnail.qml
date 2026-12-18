// After a screenshot or a recording: a thumbnail slides in at the
// bottom-right of the screen in use for a few seconds (the pointer over it
// holds it).
//   screenshot: click it or Edit: Satty. Save: into Pictures/Screenshots.
//   recording:  click it or Open: plays it. Folder, GIF, Delete (trash).

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.ui

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        property bool shown: false
        onShownChanged: if (here) Capture.thumbnailShown = shown
        readonly property bool here: modelData.name === Hyprland.focusedMonitor?.name
        visible: here && (shown || slide.running)

        anchors.bottom: true
        anchors.right: true
        margins.bottom: 12
        margins.right: 12
        exclusiveZone: 0
        implicitWidth: Capture.kind === "video" ? 340 : 280
        implicitHeight: card.height
        color: "transparent"
        WlrLayershell.namespace: "quickshell-capture"
        WlrLayershell.layer: WlrLayer.Overlay

        Connections {
            target: Capture
            function onSerialChanged() { win.shown = true; hide.restart(); }
            function onHideThumbnail() { win.shown = false; }
        }
        Timer { id: hide; interval: Capture.kind === "video" ? 9000 : 6000; onTriggered: if (!hover.hovered) win.shown = false; else restart() }

        HoverHandler { id: hover }

        Rectangle {
            id: card
            width: parent.width
            height: col.implicitHeight + 16
            // Off to the right when hidden. win.implicitWidth, not width:
            // the width changes with visibility, which waits for this slide
            // (a binding loop).
            x: win.shown ? 0 : win.implicitWidth + 20
            Behavior on x { NumberAnimation { id: slide; duration: 260; easing.type: Easing.OutCubic } }
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 6

                Image {
                    id: picture
                    readonly property string path: Capture.kind === "video" ? Capture.still : Capture.file
                    Layout.fillWidth: true
                    Layout.preferredHeight: path ? Math.min(180, width * (sourceSize.height / Math.max(1, sourceSize.width))) : 60
                    source: path ? "file://" + path + "?" + Capture.serial : ""
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    asynchronous: true
                    TapHandler {
                        onTapped: {
                            if (Capture.kind === "video") Capture.openVideo(); else Capture.edit();
                            win.shown = false;
                        }
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    // A recording: a play mark over the still.
                    Rectangle {
                        visible: Capture.kind === "video"
                        anchors.centerIn: parent
                        width: 40; height: 40; radius: 20
                        color: Qt.rgba(0, 0, 0, 0.55)
                        Label { anchors.centerIn: parent; text: "󰐊"; color: "white"; font.pixelSize: Theme.fontSize + 6 }
                    }
                }
                // A recording's buttons.
                RowLayout {
                    visible: Capture.kind === "video"
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: "󰕧 Saved"; opacity: 0.6; Layout.fillWidth: true }
                    PillButton { text: "Open"; highlighted: true; onClicked: { Capture.openVideo(); win.shown = false; } }
                    PillButton { text: "Folder"; onClicked: { Capture.showInFolder(); win.shown = false; } }
                    PillButton { text: "GIF"; onClicked: Capture.makeGif() }
                    PillButton { text: "Delete"; onClicked: { Capture.trashVideo(); win.shown = false; } }
                }
                RowLayout {
                    visible: Capture.kind === "image"
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: "󰆏 Copied"; opacity: 0.6; Layout.fillWidth: true }
                    PillButton { text: "Edit"; highlighted: true; onClicked: { Capture.edit(); win.shown = false; } }
                    PillButton {
                        text: Capture.saved ? "Saved" : "Save"
                        onClicked: Capture.saved ? Capture.openSaved() : Capture.save()
                    }
                    Label {
                        text: "󰅖"
                        opacity: 0.6
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shown = false }
                    }
                }
            }
        }
    }
}
