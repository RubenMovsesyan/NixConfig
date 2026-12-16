// Bluetooth: 󰂲 off, 󰂯 on, 󰂱 a device connected. Hidden on machines
// without Bluetooth. Pulses while connecting or pairing; a small warning
// mark means a connected device's battery is low. Hover: connected devices
// with battery. Click: the Bluetooth popup (bluetooth/BluetoothPanel.qml).

import QtQuick
import QtQuick.Layouts
import qs
import qs.bluetooth
import qs.ui

BarIcon {
    id: icon

    visible: Bt.present
    text: !Bt.enabled ? "󰂲" : Bt.connected.length > 0 ? "󰂱" : "󰂯"

    // Pulse while connecting / pairing
    SequentialAnimation on opacity {
        running: Bt.busy
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 600 }
        NumberAnimation { to: 1; duration: 600 }
        onRunningChanged: if (!running) icon.opacity = 1
    }

    // Warning mark: low battery
    Text {
        visible: Bt.anyLowBattery
        text: "!"
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 3
        font.bold: true
        color: Theme.warm
        anchors.left: parent.right
        anchors.leftMargin: -3
        anchors.top: parent.top
        anchors.topMargin: 3
    }

    // Hover card: big icon + on/off, then a row per connected device.
    tooltipItem: Component {
        ColumnLayout {
            spacing: 8

            RowLayout {
                spacing: 12
                Label {
                    text: icon.text
                    font.pixelSize: Theme.fontSize + 10
                    color: Theme.accent
                }
                ColumnLayout {
                    spacing: 1
                    Label { text: "Bluetooth"; font.bold: true; font.pixelSize: Theme.fontSize + 1 }
                    Label {
                        opacity: 0.6
                        text: Bt.blocked ? "Blocked"
                            : !Bt.enabled ? "Off"
                            : Bt.connected.length === 0 ? "On · nothing connected"
                            : `On · ${Bt.connected.length} connected`
                    }
                }
            }

            Rectangle {
                visible: Bt.connected.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.surface
            }

            ColumnLayout {
                visible: Bt.connected.length > 0
                spacing: 5

                Repeater {
                    model: Bt.connected
                    // One row per connected device: type icon, name, battery
                    delegate: RowLayout {
                        id: deviceRow
                        required property var modelData
                        readonly property int battery: Bt.battery(modelData)
                        spacing: 10
                        Label {
                            text: Bt.typeIcon(deviceRow.modelData)
                            color: Theme.accent
                            Layout.preferredWidth: 14
                        }
                        Label { text: deviceRow.modelData.name; Layout.fillWidth: true }
                        Label {
                            visible: deviceRow.battery >= 0
                            Layout.leftMargin: 8
                            text: Bt.batteryIcon(deviceRow.battery) + " " + deviceRow.battery + "%"
                            color: deviceRow.battery < Bt.lowBattery ? Theme.warm : Theme.foreground
                        }
                    }
                }
            }
        }
    }
    showTooltip: !panel.open

    onClicked: panel.toggle()

    BluetoothPanel {
        id: panel
        anchorItem: icon
    }
}
