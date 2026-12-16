// The on-screen display: a small card near the bottom of the focused
// screen showing volume, microphone mute or brightness for a moment after
// they change (replaces swayosd). The media keys call Quickshell
// (`qs ipc call audio up`, see hypr/bindings/media.lua), which changes the
// value and asks for this; volume changes from anywhere else (an app, the
// bar) show it too, except while the audio popup is open.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.audio
import qs.power
import qs.ui

Scope {
    id: osd

    property string kind: ""      // volume, mic, brightness
    property bool shown: false

    function show(k) {
        kind = k;
        shown = true;
        hideTimer.restart();
    }
    Timer { id: hideTimer; interval: 1500; onTriggered: osd.shown = false }

    // Not for the volume settling after login.
    property bool ready: false
    Timer { interval: 3000; running: true; onTriggered: osd.ready = true }

    Connections {
        target: Audio
        function onOsd(k) { osd.show(k); }
    }
    Connections {
        target: Power
        function onOsd(k) { osd.show(k); }
    }
    Connections {
        target: Audio.sink?.audio ?? null
        function onVolumeChanged() { if (osd.ready && Audio.viewers === 0) osd.show("volume"); }
        function onMutedChanged() { if (osd.ready && Audio.viewers === 0) osd.show("volume"); }
    }

    readonly property string icon: kind === "brightness" ? "󰃠"
        : kind === "mic" ? (Audio.muted(Audio.source) ? "󰍭" : "󰍬")
        : Audio.volumeIcon(Audio.sink)
    readonly property bool isMuted: kind === "mic" ? Audio.muted(Audio.source)
        : kind === "volume" ? Audio.muted(Audio.sink) : false
    readonly property real value: kind === "brightness" ? Math.max(0, Power.brightness)
        : kind === "mic" ? Audio.volume(Audio.source)
        : Audio.volume(Audio.sink)
    readonly property real to: kind === "volume" ? Audio.maxVolume : 1

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            // only on the screen being used
            visible: osd.shown && modelData.name === (Hyprland.focusedMonitor?.name ?? modelData.name)

            anchors.bottom: true
            margins.bottom: 120
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 300
            implicitHeight: 48
            color: "transparent"
            WlrLayershell.namespace: "quickshell-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}    // clicks go through to what's below

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: Theme.background
                border.color: Theme.surface
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    Label {
                        text: osd.icon
                        font.pixelSize: Theme.fontSize + 8
                        color: osd.isMuted ? Theme.warm : Theme.accent
                        Layout.preferredWidth: 24
                    }
                    Slider {
                        Layout.fillWidth: true
                        enabled: !osd.isMuted
                        value: osd.value
                        to: osd.to
                        mark: 1
                    }
                    Label {
                        text: osd.isMuted ? "Muted" : Math.round(osd.value * 100) + "%"
                        color: osd.isMuted ? Theme.warm : Theme.foreground
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 44
                    }
                }
            }
        }
    }
}
