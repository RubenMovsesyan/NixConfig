// Network: 󰀂 wired, Wi-Fi signal bars 󰤯 󰤟 󰤢 󰤥 󰤨, 󰤮 disconnected.
// Click: nmtui. (Data from NetworkManager, through Quickshell.Networking.)

import QtQuick
import Quickshell.Networking

BarIcon {
    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    // The Wi-Fi network we're on, for its signal strength
    readonly property var wifiNetwork: wifi?.networks.values.find(n => n.connected) ?? null

    readonly property var signalIcons: ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]

    function signalIcon(strength) {
        const s = strength > 1 ? strength / 100 : strength;   // 0..1 either way
        return signalIcons[Math.min(signalIcons.length - 1, Math.floor(s * signalIcons.length))];
    }

    text: wired ? "󰀂"
        : wifi ? signalIcon(wifiNetwork?.signalStrength ?? 0)
        : "󰤮"
    command: "rfkill unblock wifi; launch-tui.sh nmtui"
}
