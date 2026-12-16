// Network: 󰀂 wired, Wi-Fi signal bars 󰤯 󰤟 󰤢 󰤥 󰤨, 󰀃 hotspot, 󰤮 disconnected.
// Pulses while connecting; a small warning mark means connected but no
// internet, or a captive portal (login page). Hover: name, signal, IP,
// speed. Click: the network popup (network/NetworkPanel.qml).

import QtQuick
import qs
import qs.network

BarIcon {
    id: icon

    text: Net.wiredUp ? "󰀂"
        : Net.hotspotOn ? "󰀃"
        : Net.wifiUp ? Net.signalIcon(Net.wifiNetwork)
        : "󰤮"

    // Pulse while connecting
    SequentialAnimation on opacity {
        running: Net.busy
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 600 }
        NumberAnimation { to: 1; duration: 600 }
        onRunningChanged: if (!running) icon.opacity = 1
    }

    // Warning mark (top right of the icon)
    Text {
        visible: Net.noInternet || Net.portal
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

    tooltip: {
        const lines = [];
        if (Net.connectionName === "") lines.push(Net.busy ? "Connecting…" : "Not connected");
        else if (Net.wifiUp) lines.push(`${Net.connectionName}  ${Math.round(Net.strength(Net.wifiNetwork) * 100)}%`);
        else lines.push(Net.connectionName);
        if (Net.internetText !== "" && Net.connectionName !== "") lines.push(Net.internetText);
        if (Net.ip !== "") lines.push("IP " + Net.ip);
        if (Net.iface !== "") lines.push(`󰇚 ${Net.formatRate(Net.downRate)}  󰕒 ${Net.formatRate(Net.upRate)}`);
        return lines.join("\n");
    }
    showTooltip: !panel.open

    // Measure speed while the tooltip is up
    readonly property bool watchingSpeed: hovered && !panel.open
    onWatchingSpeedChanged: Net.speedViewers += watchingSpeed ? 1 : -1
    Component.onDestruction: if (watchingSpeed) Net.speedViewers -= 1

    onClicked: panel.toggle()

    NetworkPanel {
        id: panel
        anchorItem: icon
    }
}
