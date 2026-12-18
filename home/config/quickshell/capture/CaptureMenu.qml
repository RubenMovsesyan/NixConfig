// The capture menu (Super+Shift+P): a small card under the bar's clock on
// the screen in use. Region / Window / Screen (or R / W / S), "Also save"
// and "Include the pointer" (both off again next time), Escape closes.
// Recording joins it in step 6 (NOTES.md).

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
        visible: Capture.menuOpen && modelData.name === Hyprland.focusedMonitor?.name

        anchors.top: true
        margins.top: 6
        exclusiveZone: 0
        implicitWidth: 360
        implicitHeight: card.implicitHeight
        color: "transparent"
        WlrLayershell.namespace: "quickshell-capture"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Clicking elsewhere closes it.
        HyprlandFocusGrab {
            active: win.visible
            windows: [win]
            onCleared: Capture.menuOpen = false
        }

        Rectangle {
            id: card
            width: parent.width
            implicitHeight: col.implicitHeight + 24
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) Capture.menuOpen = false;
                else if (e.key === Qt.Key_R) Capture.take("region");
                else if (e.key === Qt.Key_W) Capture.take("window");
                else if (e.key === Qt.Key_S) Capture.take("screen");
            }

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                Heading { text: "Screenshot" }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [
                            { mode: "region", icon: "󰩭", text: "Region", key: "R" },
                            { mode: "window", icon: "󰖯", text: "Window", key: "W" },
                            { mode: "screen", icon: "󰍹", text: "Screen", key: "S" },
                        ]
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 64
                            radius: 6
                            color: hover.hovered ? Theme.surface : "transparent"
                            border.color: Theme.surface
                            border.width: 1
                            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: Capture.take(modelData.mode) }
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.icon
                                    color: Theme.accent
                                    font.pixelSize: Theme.fontSize + 8
                                }
                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.text + "  " + modelData.key
                                    opacity: 0.8
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Also save to Pictures/Screenshots"; Layout.fillWidth: true }
                    Toggle { checked: Capture.alsoSave; onToggled: on => Capture.alsoSave = on }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Include the pointer"; Layout.fillWidth: true }
                    Toggle { checked: Capture.pointer; onToggled: on => Capture.pointer = on }
                }
                Label {
                    text: "Copied to the clipboard · Esc closes"
                    opacity: 0.5
                }
            }
        }
    }
}
