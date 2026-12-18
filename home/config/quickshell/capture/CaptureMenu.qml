// The capture menu (Super+Shift+P): a small card under the bar's clock on
// the screen in use.
//   Screenshot: Region / Window / Screen (R / W / S), "Also save",
//               "Include the pointer".
//   Text:       read text or a QR code from an area (T; home/bin/screen-text).
//   Record:     Region / Window / Screen (Shift+R / W / S), desktop sound,
//               microphone; while recording: the time, Pause, Stop.
// The switches reset every time it opens. Escape closes.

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
        implicitWidth: 380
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

        // A big button: icon, name, key.
        component ModeButton: Rectangle {
            id: button
            property string icon
            property string text
            property string key
            signal picked()
            Layout.fillWidth: true
            implicitHeight: 60
            radius: 6
            color: hover.hovered ? Theme.surface : "transparent"
            border.color: Theme.surface
            border.width: 1
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: button.picked() }
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 2
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: button.icon
                    color: Theme.accent
                    font.pixelSize: Theme.fontSize + 6
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: button.text + "  " + button.key
                    opacity: 0.8
                }
            }
        }
        component Switch: RowLayout {
            property string text
            property bool checked
            signal toggled(bool on)
            Layout.fillWidth: true
            Label { text: parent.text; Layout.fillWidth: true; elide: Text.ElideRight }
            Toggle { checked: parent.checked; onToggled: on => parent.toggled(on) }
        }

        readonly property var modes: [
            { mode: "region", icon: "󰩭", text: "Region", key: "R" },
            { mode: "window", icon: "󰖯", text: "Window", key: "W" },
            { mode: "screen", icon: "󰍹", text: "Screen", key: "S" },
        ]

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
                const shift = e.modifiers & Qt.ShiftModifier;
                const mode = e.key === Qt.Key_R ? "region" : e.key === Qt.Key_W ? "window" : e.key === Qt.Key_S ? "screen" : "";
                if (e.key === Qt.Key_Escape) Capture.menuOpen = false;
                else if (e.key === Qt.Key_T && !shift) Capture.readText();
                else if (mode && shift && !Capture.recording) Capture.record(mode);
                else if (mode && !shift) Capture.take(mode);
            }

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                // ---- Screenshot ----
                Heading { text: "Screenshot" }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: win.modes
                        ModeButton {
                            required property var modelData
                            icon: modelData.icon; text: modelData.text; key: modelData.key
                            onPicked: Capture.take(modelData.mode)
                        }
                    }
                }
                Switch { text: "Also save to Pictures/Screenshots"; checked: Capture.alsoSave; onToggled: on => Capture.alsoSave = on }
                Switch { text: "Include the pointer"; checked: Capture.pointer; onToggled: on => Capture.pointer = on }

                // ---- Text and QR codes ----
                Heading { text: "Text"; Layout.topMargin: 6 }
                ModeButton {
                    icon: "󱄺"
                    text: "Text or QR code"
                    key: "T"
                    onPicked: Capture.readText()
                }

                // ---- Record ----
                Heading { text: "Record"; Layout.topMargin: 6 }
                RowLayout {
                    visible: !Capture.recording
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: win.modes
                        ModeButton {
                            required property var modelData
                            icon: modelData.mode === "screen" ? "󰕧" : modelData.icon
                            text: modelData.text; key: "⇧" + modelData.key
                            onPicked: Capture.record(modelData.mode)
                        }
                    }
                }
                Switch { visible: !Capture.recording; text: "Desktop sound"; checked: Capture.desktopSound; onToggled: on => Capture.desktopSound = on }
                Switch { visible: !Capture.recording; text: "Microphone"; checked: Capture.microphone; onToggled: on => Capture.microphone = on }
                // While recording: the time, pause, stop.
                RowLayout {
                    visible: Capture.recording
                    Layout.fillWidth: true
                    spacing: 8
                    Label { text: "●"; color: Theme.red; opacity: Capture.paused ? 0.4 : 1 }
                    Label {
                        text: (Capture.paused ? "Paused " : "Recording ") + Capture.timeText(Capture.seconds)
                        Layout.fillWidth: true
                    }
                    PillButton {
                        visible: Capture.recorder === "gsr"
                        text: Capture.paused ? "Resume" : "Pause"
                        onClicked: Capture.togglePause()
                    }
                    PillButton { text: "Stop"; highlighted: true; onClicked: Capture.stopRecording() }
                }

                Label {
                    Layout.fillWidth: true
                    text: "Screenshots go to the clipboard, recordings to Videos/Recordings. Esc closes."
                    wrapMode: Text.Wrap
                    opacity: 0.5
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
