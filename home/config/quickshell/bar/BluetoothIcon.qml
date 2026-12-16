// Bluetooth: 󰂲 off, 󰂯 on, 󰂱 a device connected. Hidden on machines
// without Bluetooth. (Click: nothing yet; Bluetooth controls come later.)

import QtQuick
import Quickshell.Bluetooth

BarIcon {
    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool connected: adapter?.devices.values.some(d => d.connected) ?? false

    visible: adapter !== null
    text: !adapter?.enabled ? "󰂲" : connected ? "󰂱" : "󰂯"
}
