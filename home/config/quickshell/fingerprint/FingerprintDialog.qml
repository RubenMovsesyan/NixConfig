// The Fingerprints dialog: enroll, test and remove fingers. A normal
// (floating) window rather than a layer like the bar popups, so the
// password prompt for enrolling can come up on top of it and get the
// keyboard. Hyprland floats and centers it (hypr/windows.lua).
//
// Opened with `qs ipc call fingerprint open`: the "Fingerprints" entry in
// the app launcher (home/desktop.nix) runs that.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.ui

Scope {
    id: dialog

    property bool open: false

    IpcHandler {
        target: "fingerprint"
        function open(): void { dialog.open = true; Fingerprint.refresh(); }
        function close(): void { dialog.close(); }
    }
    function close() { Fingerprint.cancel(); open = false; }

    FloatingWindow {
        id: win
        visible: dialog.open
        title: "Fingerprints"
        color: Theme.background
        // A fixed size: Hyprland keeps a floating window at the size it
        // first opened with, before the list has loaded.
        implicitWidth: 480
        implicitHeight: 400
        minimumSize: Qt.size(480, 400)
        maximumSize: Qt.size(480, 400)
        // Closed by Hyprland (Super+W, ...) instead of Escape.
        onVisibleChanged: if (!visible && dialog.open) dialog.close()

        // Asking "Sure?" before removing: which button is asking.
        property string confirming: ""
        Timer { id: confirmTimer; interval: 4000; onTriggered: win.confirming = "" }
        function confirm(key, action) {
            if (confirming === key) { confirming = ""; action(); }
            else { confirming = key; confirmTimer.restart(); }
        }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: {
                if (Fingerprint.busy) Fingerprint.cancel();
                else if (Fingerprint.action !== "") Fingerprint.dismiss();
                else dialog.close();
            }

            ColumnLayout {
                id: column
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                // ---- Header ----
                RowLayout {
                    spacing: 10
                    Label { text: "󰈷"; font.pixelSize: Theme.fontSize + 14; color: Theme.accent }
                    ColumnLayout {
                        spacing: 0
                        Label { text: "Fingerprints"; font.bold: true; font.pixelSize: Theme.fontSize + 2 }
                        Label {
                            opacity: 0.7
                            text: !Fingerprint.loaded ? "Looking for a reader…"
                                : !Fingerprint.hasReader ? "No fingerprint reader found"
                                : (Fingerprint.deviceName || "Fingerprint reader") + " · "
                                  + (Fingerprint.enrolled.length === 0 ? "none enrolled"
                                     : Fingerprint.enrolled.length + " enrolled")
                        }
                    }
                }

                // ---- The fingers (nothing happening) ----
                RowLayout {
                    visible: Fingerprint.hasReader && Fingerprint.action === ""
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 16
                    Repeater {
                        model: [{ name: "Left hand", fingers: Fingerprint.leftHand },
                                { name: "Right hand", fingers: Fingerprint.rightHand }]
                        ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            spacing: 4
                            Heading { text: modelData.name }
                            Repeater {
                                model: modelData.fingers
                                RowLayout {
                                    id: row
                                    required property string modelData
                                    readonly property bool enrolled: Fingerprint.isEnrolled(modelData)
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Label {
                                        text: row.enrolled ? "󰄬" : "·"
                                        color: row.enrolled ? Theme.accent : Theme.foreground
                                        opacity: row.enrolled ? 1 : 0.4
                                        Layout.preferredWidth: 14
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    Label {
                                        text: Fingerprint.shortName(row.modelData)
                                        opacity: row.enrolled ? 1 : 0.7
                                        Layout.fillWidth: true
                                    }
                                    PillButton {
                                        visible: !row.enrolled
                                        text: "Add"
                                        onClicked: Fingerprint.enroll(row.modelData)
                                    }
                                    PillButton {
                                        visible: row.enrolled
                                        text: "Test"
                                        onClicked: Fingerprint.verify(row.modelData)
                                    }
                                    PillButton {
                                        visible: row.enrolled
                                        text: win.confirming === row.modelData ? "Sure?" : "Remove"
                                        highlighted: win.confirming === row.modelData
                                        onClicked: win.confirm(row.modelData, () => Fingerprint.remove(row.modelData))
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Enrolling / testing / removing ----
                ColumnLayout {
                    visible: Fingerprint.action !== ""
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    spacing: 10

                    // The icon breathes while it waits for a touch (the
                    // animation is on a wrapper, so it doesn't fight the
                    // icon's own opacity).
                    Item {
                        id: breathe
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: icon.implicitWidth
                        implicitHeight: icon.implicitHeight
                        SequentialAnimation on opacity {
                            running: Fingerprint.phase === "scanning"
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) breathe.opacity = 1
                            NumberAnimation { to: 0.4; duration: 700 }
                            NumberAnimation { to: 1; duration: 700 }
                        }
                        Label {
                            id: icon
                            text: Fingerprint.phase === "failed" ? "󰺱" : "󰈷"
                            font.pixelSize: 64
                            color: Fingerprint.phase === "done" ? Theme.accent
                                 : Fingerprint.phase === "failed" ? Theme.warm
                                 : Theme.foreground
                            opacity: Fingerprint.phase === "waiting" ? 0.4 : 1
                        }
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        font.bold: true
                        text: Fingerprint.action === "enroll" ? "Adding your " + Fingerprint.longName(Fingerprint.finger)
                            : Fingerprint.action === "verify" ? "Testing your " + Fingerprint.longName(Fingerprint.finger)
                            : Fingerprint.finger ? "Removing your " + Fingerprint.longName(Fingerprint.finger)
                            : "Removing all fingerprints"
                    }

                    // Touches so far: one dot per touch the reader needs.
                    Row {
                        visible: Fingerprint.action === "enroll" && Fingerprint.stages > 0
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6
                        Repeater {
                            model: Fingerprint.stages
                            Rectangle {
                                required property int index
                                width: 14; height: 14; radius: 7
                                color: index < Fingerprint.stage ? Theme.accent : "transparent"
                                border.color: index < Fingerprint.stage ? Theme.accent : Theme.surface
                                border.width: 2
                            }
                        }
                    }
                    Label {
                        visible: Fingerprint.action === "enroll" && Fingerprint.stages <= 0 && Fingerprint.stage > 0
                        Layout.alignment: Qt.AlignHCenter
                        text: Fingerprint.stage + (Fingerprint.stage === 1 ? " touch" : " touches") + " so far"
                    }

                    Label {
                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: Fingerprint.message
                        color: Fingerprint.phase === "failed" ? Theme.warm : Theme.foreground
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        PillButton {
                            visible: Fingerprint.busy
                            text: "Cancel"
                            onClicked: Fingerprint.cancel()
                        }
                        PillButton {
                            visible: !Fingerprint.busy && Fingerprint.phase === "failed"
                                     && Fingerprint.action !== "delete"
                            text: "Try again"
                            onClicked: Fingerprint.action === "enroll"
                                ? Fingerprint.enroll(Fingerprint.finger)
                                : Fingerprint.verify(Fingerprint.finger)
                        }
                        PillButton {
                            visible: !Fingerprint.busy
                            text: Fingerprint.phase === "done" ? "Done" : "Back"
                            highlighted: true
                            onClicked: Fingerprint.dismiss()
                        }
                    }
                }

                Item { Layout.fillHeight: true }    // pushes the footer down

                // ---- Footer ----
                Label {
                    visible: Fingerprint.hasReader && Fingerprint.action === ""
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    opacity: 0.6
                    text: "An enrolled finger unlocks the lock screen and works for sudo and the console login. Adding or removing asks for your password."
                }
                RowLayout {
                    visible: Fingerprint.action === ""
                    Layout.fillWidth: true
                    PillButton {
                        visible: Fingerprint.enrolled.length > 0
                        text: win.confirming === "all" ? "Sure? Remove all" : "Remove all"
                        highlighted: win.confirming === "all"
                        onClicked: win.confirm("all", () => Fingerprint.removeAll())
                    }
                    Item { Layout.fillWidth: true }
                    PillButton { text: "Close"; onClicked: dialog.close() }
                }
            }
        }
    }
}
