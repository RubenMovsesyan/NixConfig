// The audio popup, opened by clicking the bar's volume icon (the window
// itself, placement and closing are ui/BarPopup.qml's).
//
// Top to bottom: output (volume, Bluetooth mode, choose device), boost,
// microphone (volume, live level, choose device), now playing,
// notification sounds (on/off, volume, which sounds), then the apps playing
// sound last, in a box of fixed height, so apps starting and
// stopping never move anything else.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs
import qs.notifications
import qs.ui

BarPopup {
    id: panel
    name: "audio"

    onOpenChanged: Audio.viewers += open ? 1 : -1
    Component.onDestruction: if (open) Audio.viewers -= 1

    // A device in a list: icon, name, a check on the current default.
    component DeviceRow: Rectangle {
        id: device
        property var node
        property string icon
        property bool current
        signal picked()
        Layout.fillWidth: true
        implicitHeight: 24
        radius: 4
        color: deviceMouse.containsMouse ? Theme.surface : "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 8
            Label { text: device.icon; color: device.current ? Theme.accent : Theme.foreground; Layout.preferredWidth: 14 }
            Label {
                text: Audio.deviceName(device.node)
                color: device.current ? Theme.accent : Theme.foreground
                font.bold: device.current
                Layout.fillWidth: true
            }
            Label { visible: device.current; text: "󰄬"; color: Theme.accent }
        }
        MouseArea {
            id: deviceMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: device.picked()
        }
    }

    // A volume line: mute button (the icon), name, %, slider.
    component VolumeControl: ColumnLayout {
        id: control
        property var node
        property string icon
        property real level: -1
        property real to: 1
        Layout.fillWidth: true
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Label {
                text: control.icon
                font.pixelSize: Theme.fontSize + 6
                color: Audio.muted(control.node) ? Theme.warm : Theme.accent
                Layout.preferredWidth: 22
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleMute(control.node)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { text: Audio.deviceName(control.node); font.bold: true; Layout.fillWidth: true }
                Label {
                    text: Audio.muted(control.node) ? "Muted" : Audio.percent(control.node) + "%"
                    color: Audio.muted(control.node) ? Theme.warm : Theme.foreground
                    opacity: Audio.muted(control.node) ? 1 : 0.6
                }
            }
        }
        Slider {
            Layout.fillWidth: true
            value: Audio.volume(control.node)
            to: control.to
            mark: 1
            level: control.level
            onMoved: v => Audio.setVolume(control.node, v)
        }
    }

    // -- Output --
    Heading { text: "Output" }
    VolumeControl {
        visible: Audio.sink !== null
        node: Audio.sink
        icon: Audio.volumeIcon(Audio.sink)
        to: Audio.maxVolume
    }
    Label { visible: Audio.sink === null; text: "No output"; opacity: 0.6 }

    // Bluetooth headphones: sound quality vs mic
    RowLayout {
        visible: Audio.sinkIsBluetooth && Audio.qualityProfile !== null && Audio.headsetProfile !== null
        Layout.fillWidth: true
        spacing: 6
        Label { text: "Mode"; opacity: 0.6; Layout.fillWidth: true }
        PillButton {
            text: "High quality"
            highlighted: !Audio.headsetMode
            onClicked: Audio.setBluetoothProfile(Audio.qualityProfile)
        }
        PillButton {
            text: "Headset (mic)"
            highlighted: Audio.headsetMode
            onClicked: Audio.setBluetoothProfile(Audio.headsetProfile)
        }
    }

    Repeater {
        model: ScriptModel { values: Audio.sinks.length > 1 ? Audio.sinks : [] }
        delegate: DeviceRow {
            required property var modelData
            node: modelData
            icon: Audio.sinkIcon(modelData)
            current: modelData === Audio.sink
            onPicked: Audio.setDefaultSink(modelData)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Label { text: "Allow volume above 100%"; opacity: 0.8; Layout.fillWidth: true }
        Toggle { checked: Audio.boost; onToggled: on => Audio.setBoost(on) }
    }

    // -- Microphone --
    Heading { text: "Microphone" }
    VolumeControl {
        visible: Audio.source !== null
        node: Audio.source
        icon: Audio.muted(Audio.source) ? "󰍭" : Audio.sourceIcon(Audio.source)
        level: Audio.micLevel
    }
    Label { visible: Audio.source === null; text: "No microphone"; opacity: 0.6 }
    Repeater {
        model: ScriptModel { values: Audio.sources.length > 1 ? Audio.sources : [] }
        delegate: DeviceRow {
            required property var modelData
            node: modelData
            icon: Audio.sourceIcon(modelData)
            current: modelData === Audio.source
            onPicked: Audio.setDefaultSource(modelData)
        }
    }

    // -- Now playing --
    Heading {
        visible: Audio.player !== null
        text: "Now playing"
    }
    RowLayout {
        visible: Audio.player !== null
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            radius: 6
            color: Theme.surface
            clip: true
            Image {
                anchors.fill: parent
                source: Audio.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
            }
            Label {
                anchors.centerIn: parent
                visible: !(Audio.player?.trackArtUrl)
                text: "󰎆"
                font.pixelSize: Theme.fontSize + 8
                opacity: 0.6
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                Layout.fillWidth: true
                text: Audio.player?.trackTitle || "Nothing playing"
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: Audio.player?.trackArtist || ""
                visible: text !== ""
                opacity: 0.7
            }
            RowLayout {
                spacing: 14
                Label {
                    text: "󰒮"
                    opacity: Audio.player?.canGoPrevious ? 1 : 0.3
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Audio.player.previous() }
                }
                Label {
                    text: Audio.player?.isPlaying ? "󰏤" : "󰐊"
                    font.pixelSize: Theme.fontSize + 4
                    color: Theme.accent
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Audio.player.togglePlaying() }
                }
                Label {
                    text: "󰒭"
                    opacity: Audio.player?.canGoNext ? 1 : 0.3
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Audio.player.next() }
                }
                Item { Layout.fillWidth: true }
                // which app; click to switch when several are open
                Label {
                    text: (Audio.player?.identity ?? "") + (Audio.players.length > 1 ? " 󰁔" : "")
                    opacity: 0.6
                    Layout.maximumWidth: 110
                    MouseArea {
                        anchors.fill: parent
                        enabled: Audio.players.length > 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Audio.nextPlayer()
                    }
                }
            }
        }
    }

    // -- Notification sounds (notifications/Notifs.qml plays them) --
    Heading {
        text: "Notification sounds"
        showToggle: true
        checked: Notifs.settings.sound
        onToggled: on => Notifs.settings.sound = on
    }
    RowLayout {
        visible: Notifs.settings.sound
        Layout.fillWidth: true
        spacing: 8
        Label { text: "󰂚"; color: Theme.accent; Layout.preferredWidth: 18 }
        Slider {
            Layout.fillWidth: true
            value: Notifs.settings.soundVolume
            to: 1
            step: 0.05
            onMoved: v => Notifs.settings.soundVolume = v
        }
        Label { text: Math.round(Notifs.settings.soundVolume * 100) + "%"; Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight }
        // Hear it at this volume.
        Label {
            text: "󰐊"
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.preview(Notifs.settings.soundNormal) }
        }
    }
    Expander { id: soundChoice; visible: Notifs.settings.sound; title: "Which sounds…" }
    Repeater {
        // Picking one plays it.
        model: soundChoice.expanded && Notifs.settings.sound
            ? [{ k: "soundNormal", t: "Notifications" }, { k: "soundCritical", t: "Critical" }] : []
        ColumnLayout {
            id: choice
            required property var modelData
            Layout.fillWidth: true
            Layout.leftMargin: 14
            spacing: 4
            Label { text: choice.modelData.t; opacity: 0.7 }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: Notifs.soundChoices
                    PillButton {
                        required property var modelData
                        readonly property string setting: choice.modelData.k
                        text: modelData.name
                        highlighted: Notifs.settings[setting] === modelData.id
                        onClicked: { Notifs.settings[setting] = modelData.id; Notifs.preview(modelData.id); }
                    }
                }
            }
        }
    }

    // -- Apps: last, fixed height --
    Heading { text: "Apps" }
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 4 * 44    // room for four apps; scrolls past that

        ListView {
            anchors.fill: parent
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: Audio.streams }
            delegate: AppRow {}
        }
        Label {
            anchors.centerIn: parent
            visible: Audio.streams.length === 0
            text: "No apps are playing sound"
            opacity: 0.6
        }
    }
}
