// Volume of the default output: 󰕿 󰖀 󰕾 by level, 󰝟 muted. Scroll to change
// it by 5%, click for wiremix. (Data from PipeWire.)

import QtQuick
import Quickshell.Services.Pipewire

BarIcon {
    id: volume

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real level: sink?.audio?.volume ?? 0   // 0..1 (more if boosted)

    readonly property var levelIcons: ["󰕿", "󰖀", "󰕾"]

    // PipeWire only sends a node's volume to objects that "track" it.
    PwObjectTracker {
        objects: [volume.sink]
    }

    text: muted ? "󰝟" : levelIcons[Math.min(levelIcons.length - 1, Math.floor(level * levelIcons.length))]
    command: "launch-tui.sh wiremix"

    onWheel: steps => {
        if (sink?.audio)
            sink.audio.volume = Math.max(0, Math.min(1, level + steps * 0.05));
    }
}
