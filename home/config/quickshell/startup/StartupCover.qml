// The startup cover: the blurred wallpaper over everything on every screen
// while the desktop starts, then a fade to the sharp wallpaper and the bar.
// Hyprland shows the same blurred picture first (swaybg, hypr/autostart.lua),
// as the boot splash did, so boot -> lock -> desktop is one picture.
//
// Two ways in (modules/desktop/startup.nix):
//  - at boot, greetd starts the desktop without a password
//    (DESKTOP_STARTUP_LOCK=1): the cover locks the session at once (a real
//    Wayland session lock, the login screen's look: time, date, name,
//    password). The password (PAM service "desktop-unlock") also unlocks
//    the keyring. Then the lock's text fades, the lock lets go, and the
//    cover underneath (the same picture) fades to the desktop.
//  - after the greeter (a login after logging out): the cover shows the
//    loading lines (lines.txt, as on the boot splash) until the desktop is
//    ready.
//
// Only once per Hyprland session: a marker in the runtime dir, named after
// the session, keeps Quickshell restarts and reloads from showing it again.
// The cover swaps the blurred swaybg for the wallpaper service (sharp, home/
// theming/default.nix) under itself. "Ready" = the wallpaper service is
// running, and the cover has shown long enough (2.5 s: one line read; just
// a moment after the lock); 10 s at most.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pam
import qs

Scope {
    id: cover

    // Started by greetd at boot, unlocked: lock first.
    readonly property bool bootLogin: Quickshell.env("DESKTOP_STARTUP_LOCK") === "1"
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""

    property bool active: false       // shown (until faded)
    property bool locked: false       // the boot lock is up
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
            cover.locked = cover.active && cover.bootLogin;
            // Not covering (a Quickshell restart): the wallpaper right away.
            if (!cover.active) startWallpaper.running = true;
        }
    }
    // The sharp wallpaper in place of the blurred one ([s]: a pattern that
    // doesn't match this command line itself).
    Process {
        id: startWallpaper
        command: ["sh", "-c", "systemctl --user start wallpaper.service; pkill -f '[s]waybg.*wallpaper-blurred'"]
    }
    // Covering: a moment after the cover's first frame.
    Timer { running: cover.active; interval: 300; onTriggered: startWallpaper.running = true }

    // ---- The loading lines (after the greeter) ----
    FileView { id: linesFile; path: Qt.resolvedUrl("lines.txt").toString().replace("file://", ""); blockLoading: true }
    readonly property var lines: linesFile.text().split("\n").filter(l => l.trim() !== "" && !l.startsWith("#"))
    property int line: Math.floor(Math.random() * Math.max(1, lines.length))
    Timer {
        running: cover.active && !cover.leaving && !cover.bootLogin
        interval: 3000
        repeat: true
        onTriggered: cover.line = (cover.line + 1) % Math.max(1, cover.lines.length)
    }

    // ---- Ready? (counted from when the lock lets go) ----
    Timer { running: cover.active && !cover.locked; interval: cover.bootLogin ? 500 : 2500; onTriggered: cover.minDone = true }
    Timer { running: cover.active && !cover.locked; interval: 10000; onTriggered: cover.ready = true }
    Process {
        id: check
        command: ["systemctl", "--user", "is-active", "--quiet", "wallpaper.service"]
        onExited: code => { if (code === 0) cover.ready = true; }
    }
    Timer {
        running: cover.active && !cover.locked && !cover.ready
        interval: 300
        repeat: true
        onTriggered: check.running = true
    }
    // Ready and shown long enough: fade (the swaybg wallpaper gets a moment
    // to draw first).
    Timer {
        running: cover.active && !cover.locked && cover.ready && cover.minDone && !cover.leaving
        interval: 400
        onTriggered: cover.leaving = true
    }

    // ---- The cover ----
    Variants {
        model: cover.active ? Quickshell.screens : []

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-startup"
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Theme.background
                opacity: cover.leaving ? 0 : 1
                // Fade as one picture (otherwise the background colour and
                // the picture fade separately, and the dark colour shows
                // through halfway).
                layer.enabled: true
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
                    visible: !cover.bootLogin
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

    // ---- The boot lock ----
    property string password: ""
    property string message: ""
    property bool busy: false         // waiting for PAM
    property int attempt: 0           // bumped on a failure: clears the field
    property bool unlocking: false    // the text fading before the lock lets go
    property string name: ""          // the user's full name (or login name)

    Process {
        running: cover.bootLogin
        command: ["sh", "-c", 'getent passwd "$USER" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: cover.name = text.trim() || (Quickshell.env("USER") ?? "") }
    }

    function unlock(pw) {
        if (busy || pw === "") return;
        password = pw;
        message = "";
        busy = true;
        pam.start();
    }

    // PAM asks for the password; we answer with the one typed.
    PamContext {
        id: pam
        config: "desktop-unlock"
        onPamMessage: {
            if (pam.responseRequired) pam.respond(cover.password);
            else if (pam.messageIsError) cover.message = pam.message;
        }
        onCompleted: result => {
            cover.busy = false;
            cover.password = "";
            if (result === PamResult.Success) {
                cover.unlocking = true;
            } else {
                cover.message = "Wrong password";
                cover.attempt += 1;
            }
        }
        onError: {
            cover.busy = false;
            cover.password = "";
            cover.message = "Couldn't check the password";
            cover.attempt += 1;
        }
    }
    // The text has faded: let go (the cover underneath is the same picture).
    Timer { running: cover.unlocking; interval: 400; onTriggered: cover.locked = false }

    // Hyprland's autostart locks with hyprlock if this marker doesn't show
    // up (Quickshell didn't start or couldn't lock).
    Process { id: lockedMarker; command: ["sh", "-c", 'touch "$XDG_RUNTIME_DIR/startup-locked-$HYPRLAND_INSTANCE_SIGNATURE"'] }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    WlSessionLock {
        locked: cover.locked
        onSecureChanged: {
            if (!secure) return;
            lockedMarker.running = true;
            // Hyprland's key bindings were off until now (an empty submap,
            // hypr/autostart.lua); locked, they're safe to turn back on.
            Hyprland.dispatch('hl.dsp.submap("reset")');
        }

        WlSessionLockSurface {
            id: surface
            color: Theme.background
            // The password field is on the screen in use; the others show
            // the time only.
            readonly property bool main: screen?.name === (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name)

            Image {
                anchors.fill: parent
                source: Theme.wallpaperBlurred ? "file://" + Theme.wallpaperBlurred : ""
                fillMode: Image.PreserveAspectCrop
            }

            ColumnLayout {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -60
                spacing: 8
                // Fades in over the picture, and out before unlocking.
                property bool shown: false
                Component.onCompleted: shown = true
                opacity: shown && !cover.unlocking ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(clock.date, "hh:mm")
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: 128
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(clock.date, "dddd, d MMMM")
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: 26
                }
                Item { implicitHeight: 40 }
                Text {
                    visible: surface.main
                    Layout.alignment: Qt.AlignHCenter
                    text: cover.name
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: 18
                    opacity: 0.8
                }

                // The password field.
                Rectangle {
                    visible: surface.main
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 320
                    implicitHeight: 50
                    color: Theme.surface
                    border.width: 2
                    border.color: cover.busy ? Theme.warm
                        : cover.message !== "" ? Theme.red : Theme.accent

                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.margins: 12
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: Theme.foreground
                        font.family: Theme.font
                        font.pixelSize: 18
                        focus: surface.main
                        enabled: !cover.busy && !cover.unlocking
                        onAccepted: cover.unlock(text)
                        onTextChanged: if (text !== "") cover.message = ""
                        Connections {
                            target: cover
                            function onAttemptChanged() { input.text = ""; input.forceActiveFocus(); }
                        }
                        Keys.onEscapePressed: text = ""
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: input.text === ""
                        text: cover.busy ? "Checking…" : "Password"
                        font.italic: true
                        color: Theme.foreground
                        opacity: 0.5
                        font.family: Theme.font
                        font.pixelSize: 16
                    }
                }
                Text {
                    visible: surface.main
                    Layout.alignment: Qt.AlignHCenter
                    text: cover.message
                    color: Theme.red
                    font.family: Theme.font
                    font.pixelSize: 14
                }
            }
        }
    }
}
