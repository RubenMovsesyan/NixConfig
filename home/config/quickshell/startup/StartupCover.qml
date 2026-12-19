// The loading cover, right after login: the blurred wallpaper and the
// loading lines (lines.txt, as on the boot splash), over everything on
// every screen, until the desktop is ready; then it fades away to the
// sharp wallpaper and the bar.
//
// Only once per Hyprland session: a marker in the runtime dir, named after
// the session, keeps Quickshell restarts and reloads from showing it again.
// The cover starts the wallpaper (swaybg, home/theming/default.nix) once it
// is on screen, so the sharp picture doesn't show first. "Ready" = the
// wallpaper service is running, and at least 2.5 s have passed (one line
// read); 10 s at most.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

Scope {
    id: cover

    property bool active: false       // shown (until faded)
    property bool leaving: false      // fading out
    property bool minDone: false
    property bool ready: false

    // First start in this session? (exit 0: yes, and leaves the marker)
    Process {
        running: true
        command: ["sh", "-c", 'f="$XDG_RUNTIME_DIR/startup-cover-$HYPRLAND_INSTANCE_SIGNATURE"; '
            + '[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && [ ! -e "$f" ] && touch "$f"']
        onExited: code => {
            cover.active = code === 0;
            // Not covering (a Quickshell restart): the wallpaper right away.
            if (!cover.active) startWallpaper.running = true;
        }
    }
    Process { id: startWallpaper; command: ["systemctl", "--user", "start", "wallpaper.service"] }
    // Covering: start it a moment after the cover's first frame.
    Timer { running: cover.active; interval: 300; onTriggered: startWallpaper.running = true }

    // The lines, read from lines.txt next to this file.
    FileView { id: linesFile; path: Qt.resolvedUrl("lines.txt").toString().replace("file://", ""); blockLoading: true }
    readonly property var lines: linesFile.text().split("\n").filter(l => l.trim() !== "" && !l.startsWith("#"))
    property int line: Math.floor(Math.random() * Math.max(1, lines.length))
    Timer {
        running: cover.active && !cover.leaving
        interval: 3000
        repeat: true
        onTriggered: cover.line = (cover.line + 1) % Math.max(1, cover.lines.length)
    }

    Timer { running: cover.active; interval: 2500; onTriggered: cover.minDone = true }
    Timer { running: cover.active; interval: 10000; onTriggered: cover.ready = true }
    Process {
        id: check
        command: ["systemctl", "--user", "is-active", "--quiet", "wallpaper.service"]
        onExited: code => { if (code === 0) cover.ready = true; }
    }
    Timer {
        running: cover.active && !cover.ready
        interval: 300
        repeat: true
        onTriggered: check.running = true
    }
    // Ready and shown long enough: fade (the swaybg wallpaper gets a moment
    // to draw first).
    Timer {
        running: cover.active && cover.ready && cover.minDone && !cover.leaving
        interval: 400
        onTriggered: cover.leaving = true
    }

    Variants {
        model: cover.active ? Quickshell.screens : []

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-startup"
            color: "transparent"

            Rectangle {
                id: content
                anchors.fill: parent
                color: Theme.background
                opacity: cover.leaving ? 0 : 1
                Behavior on opacity {
                    NumberAnimation { duration: 900; easing.type: Easing.InOutQuad }
                }
                // Faded out: gone for good.
                onOpacityChanged: if (opacity === 0) cover.active = false

                Image {
                    anchors.fill: parent
                    source: Theme.wallpaperBlurred ? "file://" + Theme.wallpaperBlurred : ""
                    fillMode: Image.PreserveAspectCrop
                }
                Text {
                    id: text
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.62
                    text: cover.lines[cover.line] ?? ""
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: 22
                    // Each new line fades in.
                    onTextChanged: { opacity = 0; fadeIn.restart(); }
                    NumberAnimation on opacity { id: fadeIn; from: 0; to: 1; duration: 400 }
                }
            }
        }
    }
}
