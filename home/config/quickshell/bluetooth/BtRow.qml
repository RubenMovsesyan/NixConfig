// One Bluetooth device in the popup.
//
// Paired device: click to connect or disconnect; the chevron opens its
// menu: auto-connect, rename, forget. New device: click to pair, trust and
// connect in one go (click again while pairing to cancel).

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs
import qs.ui

ColumnLayout {
    id: row

    required property var modelData
    required property int index
    // While a row is being removed its device is briefly null: use a
    // harmless stand-in then, instead of errors from every binding.
    readonly property var device: modelData ?? ({ name: "", address: "", paired: false,
        connected: false, pairing: false, trusted: false, icon: "", batteryAvailable: false,
        state: BluetoothDeviceState.Disconnected })
    property bool expanded: false

    readonly property string failure: Bt.failures[device.address] ?? ""
    readonly property int battery: Bt.battery(device)
    readonly property string status: device.pairing ? "pairing…"
        : device.state === BluetoothDeviceState.Connecting ? "connecting…"
        : device.state === BluetoothDeviceState.Disconnecting ? "disconnecting…"
        : ""

    spacing: 4
    width: ListView.view ? ListView.view.width : implicitWidth
    Layout.fillWidth: true            // when in a column instead of a list

    onExpandedChanged: if (expanded) {
        renameField.text = device.name;
        Qt.callLater(() => row.ListView.view?.positionViewAtIndex(row.index, ListView.Contain));
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 26
        radius: 4
        color: mouse.containsMouse ? Theme.surface : "transparent"

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const d = row.device;
                if (d.pairing) Bt.cancelPair(d);
                else if (!d.paired) Bt.pairAndConnect(d);
                else if (d.connected) Bt.disconnect(d);
                else Bt.connect(d);
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 8

            Label {
                text: Bt.typeIcon(row.device)
                color: row.device.connected ? Theme.accent : Theme.foreground
                Layout.preferredWidth: 14
            }
            Label {
                Layout.fillWidth: true
                text: row.device.name
                color: row.device.connected ? Theme.accent : Theme.foreground
                font.bold: row.device.connected
            }
            Label {
                visible: row.status !== ""
                text: row.status
                SequentialAnimation on opacity {
                    running: row.status !== ""
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 500 }
                    NumberAnimation { to: 0.9; duration: 500 }
                }
            }
            Label {
                visible: row.battery >= 0 && row.status === ""
                text: Bt.batteryIcon(row.battery) + " " + row.battery + "%"
                color: row.battery < Bt.lowBattery ? Theme.warm : Theme.foreground
                opacity: row.battery < Bt.lowBattery ? 1 : 0.7
            }
            Label {
                visible: row.device.paired
                text: row.expanded ? "󰅃" : "󰅀"
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.expanded = !row.expanded
                }
            }
        }
    }

    Label {
        visible: row.failure !== ""
        Layout.leftMargin: 28
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: "󰀦 " + row.failure
        color: Theme.warm
    }

    // The menu of a paired device
    ColumnLayout {
        visible: row.expanded && row.device.paired
        Layout.fillWidth: true
        Layout.leftMargin: 28
        Layout.rightMargin: 6
        Layout.bottomMargin: 4
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Label { text: "Connect automatically"; Layout.fillWidth: true; opacity: 0.8 }
            Toggle {
                checked: row.device.trusted
                onToggled: on => Bt.setTrusted(row.device, on)
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Field {
                id: renameField
                Layout.fillWidth: true
                placeholder: "Name"
                onAccepted: saveName.clicked()
            }
            PillButton {
                id: saveName
                text: "Rename"
                enabled: renameField.text !== "" && renameField.text !== row.device.name
                onClicked: Bt.rename(row.device, renameField.text)
            }
        }
        RowLayout {
            spacing: 6
            PillButton {
                text: row.device.connected ? "Disconnect" : "Connect"
                highlighted: !row.device.connected
                onClicked: row.device.connected ? Bt.disconnect(row.device) : Bt.connect(row.device)
            }
            PillButton {
                text: "Forget"
                onClicked: { row.expanded = false; Bt.forget(row.device); }
            }
        }
    }
}
