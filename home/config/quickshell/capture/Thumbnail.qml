// After a screenshot: a thumbnail slides in at the bottom-right of the
// screen in use for a few seconds (the pointer over it holds it). Click it
// or Edit: Satty. Save: into Pictures/Screenshots. ×: away.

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
        implicitWidth: 280
        implicitHeight: card.height
        color: "transparent"
        WlrLayershell.namespace: "quickshell-capture"
        WlrLayershell.layer: WlrLayer.Overlay

        Connections {
            target: Capture
            function onSerialChanged() { win.shown = true; hide.restart(); }
            function onHideThumbnail() { win.shown = false; }
        }
        Timer { id: hide; interval: 6000; onTriggered: if (!hover.hovered) win.shown = false; else restart() }

        HoverHandler { id: hover }

        Rectangle {
            id: card
            width: parent.width
            height: col.implicitHeight + 16
            x: win.shown ? 0 : width + 20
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
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(180, width * (sourceSize.height / Math.max(1, sourceSize.width)))
                    source: Capture.file ? "file://" + Capture.file + "?" + Capture.serial : ""
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    asynchronous: true
                    TapHandler { onTapped: { Capture.edit(); win.shown = false; } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                RowLayout {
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
