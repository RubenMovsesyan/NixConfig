// Volume of the default output: 󰕿 󰖀 󰕾 by level, 󰝟 muted (warm color).
// Scroll: ±5%. Right click: mute. Click: the audio popup
// (audio/AudioPanel.qml). Hover: output, microphone, now playing.

import QtQuick
import QtQuick.Layouts
import qs
import qs.audio
import qs.ui

BarIcon {
    id: icon

    text: Audio.volumeIcon(Audio.sink)
    color: Audio.muted(Audio.sink) ? Theme.warm : Theme.foreground

    onWheel: steps => Audio.changeVolume(Audio.sink, steps * 0.05)
    onRightClicked: Audio.toggleMute(Audio.sink)
    onClicked: panel.toggle()

    // Hover card: output and microphone with their levels, then what's
    // playing.
    tooltipItem: Component {
        ColumnLayout {
            spacing: 8

            RowLayout {
                spacing: 12
                Label {
                    text: icon.text
                    font.pixelSize: Theme.fontSize + 10
                    color: Audio.muted(Audio.sink) ? Theme.warm : Theme.accent
                    Layout.preferredWidth: 26
                }
                ColumnLayout {
                    spacing: 1
                    Label { text: Audio.deviceName(Audio.sink); font.bold: true; font.pixelSize: Theme.fontSize + 1 }
                    Label {
                        opacity: 0.6
                        text: Audio.muted(Audio.sink) ? "Muted" : `Volume ${Audio.percent(Audio.sink)}%`
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.surface }

            GridLayout {
                columns: 2
                columnSpacing: 10
                rowSpacing: 5

                Label {
                    visible: Audio.source !== null
                    text: Audio.muted(Audio.source) ? "󰍭" : Audio.sourceIcon(Audio.source)
                    color: Audio.muted(Audio.source) ? Theme.warm : Theme.accent
                }
                Label {
                    visible: Audio.source !== null
                    text: Audio.deviceName(Audio.source)
                        + (Audio.muted(Audio.source) ? " · muted" : ` · ${Audio.percent(Audio.source)}%`)
                }

                Label { visible: Audio.player !== null; text: Audio.player?.isPlaying ? "󰐊" : "󰏤"; color: Theme.accent }
                Label {
                    visible: Audio.player !== null
                    text: (Audio.player?.trackTitle || "Nothing playing")
                        + (Audio.player?.trackArtist ? " · " + Audio.player.trackArtist : "")
                    Layout.maximumWidth: 260
                }

                Label { visible: Audio.streams.length > 0; text: "󰎆"; color: Theme.accent }
                Label {
                    visible: Audio.streams.length > 0
                    text: Audio.streams.length === 1 ? "1 app playing" : `${Audio.streams.length} apps playing`
                }
            }
        }
    }
    showTooltip: !panel.open

    AudioPanel {
        id: panel
        anchorItem: icon
    }
}
