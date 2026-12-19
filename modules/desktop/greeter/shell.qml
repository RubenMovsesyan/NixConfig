// The login screen: a Quickshell config run by the greeter's Hyprland
// (modules/desktop/startup.nix), as the "greeter" user, before anyone has
// logged in. Laid out like the lock screen (home/config/hypr/hyprlock.conf):
// the blurred wallpaper, the time, the date, the name, a password field.
//
// config.json (next to this file, written by Nix): user, name, the session
// command, the wallpaper, font and colours.
//
// greetd's steps (Quickshell.Services.Greetd):
//   createSession(user) -> authMessage (PAM asks for the password)
//   respond(password)   -> readyToLaunch, or authFailure (wrong password)
//   launch(command)     -> greetd starts the session when this greeter
//                          (and its Hyprland) has exited

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    FileView { id: configFile; path: Quickshell.shellDir + "/config.json"; blockLoading: true }
    readonly property var cfg: JSON.parse(configFile.text())

    property string password: ""
    property string message: ""
    property bool busy: false      // waiting for PAM
    property int attempt: 0        // bumped on a failure: clears the field
    property bool failed: false    // after a wrong password greetd drops the
                                   // connection: ignore the error that follows

    function login(pw) {
        if (busy || pw === "") return;
        password = pw;
        message = "";
        failed = false;
        busy = true;
        Greetd.createSession(cfg.user);
    }

    Connections {
        target: Greetd
        function onAuthMessage(text, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(root.password);
            else if (error) root.message = text;
        }
        function onReadyToLaunch() {
            root.message = "";
            Greetd.launch(root.cfg.command, [], true);
        }
        function onAuthFailure(text) {
            root.busy = false;
            root.password = "";
            root.message = "Wrong password";
            root.failed = true;
            root.attempt += 1;
        }
        function onError(text) {
            root.busy = false;
            root.password = "";
            if (!root.failed) root.message = text;
            root.attempt += 1;
        }
    }

    // The time (to the minute).
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            // The password field is on the screen in use (the others show
            // the time only), so only one window takes the keyboard.
            readonly property bool main: modelData.name === (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name)

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "greeter"
            WlrLayershell.keyboardFocus: main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: root.cfg.colors.background

            Image {
                anchors.fill: parent
                source: "file://" + root.cfg.wallpaper
                fillMode: Image.PreserveAspectCrop
            }

            ColumnLayout {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -60
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(clock.date, "hh:mm")
                    color: root.cfg.colors.foreground
                    font.family: root.cfg.font
                    font.pixelSize: 128
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(clock.date, "dddd, d MMMM")
                    color: root.cfg.colors.foreground
                    font.family: root.cfg.font
                    font.pixelSize: 26
                }
                Item { implicitHeight: 40 }
                Text {
                    visible: win.main
                    Layout.alignment: Qt.AlignHCenter
                    text: root.cfg.name
                    color: root.cfg.colors.foreground
                    font.family: root.cfg.font
                    font.pixelSize: 18
                    opacity: 0.8
                }

                // The password field.
                Rectangle {
                    visible: win.main
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 320
                    implicitHeight: 50
                    color: root.cfg.colors.surface
                    border.width: 2
                    border.color: root.busy ? root.cfg.colors.warm
                        : root.message !== "" ? root.cfg.colors.red : root.cfg.colors.accent

                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.margins: 12
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: root.cfg.colors.foreground
                        font.family: root.cfg.font
                        font.pixelSize: 18
                        focus: win.main
                        enabled: !root.busy
                        onAccepted: root.login(text)
                        onTextChanged: if (text !== "") root.message = ""
                        Connections {
                            target: root
                            function onAttemptChanged() { input.text = ""; input.forceActiveFocus(); }
                        }
                        Keys.onEscapePressed: text = ""
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: input.text === ""
                        text: root.busy ? "Checking…" : "Password"
                        font.italic: true
                        color: root.cfg.colors.foreground
                        opacity: 0.5
                        font.family: root.cfg.font
                        font.pixelSize: 16
                    }
                }
                Text {
                    visible: win.main
                    Layout.alignment: Qt.AlignHCenter
                    text: root.message
                    color: root.cfg.colors.red
                    font.family: root.cfg.font
                    font.pixelSize: 14
                }
            }
        }
    }
}
