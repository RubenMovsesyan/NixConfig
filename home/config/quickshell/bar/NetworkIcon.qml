// Network: 󰀂 wired, Wi-Fi signal bars 󰤯 󰤟 󰤢 󰤥 󰤨, 󰀃 hotspot, 󰤮 disconnected.
// Pulses while connecting; a small warning mark means connected but no
// internet, or a captive portal (login page). Hover: name, signal, IP,
// speed. Click: the network popup (network/NetworkPanel.qml).

import QtQuick
import QtQuick.Layouts
import qs
import qs.network
import qs.ui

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

    // Hover card: big icon + name + kind of connection, then a row per
    // detail with its own icon. Speeds are padded to a fixed width (the
    // font is monospaced) so the card doesn't change size every second.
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
                    Label {
                        text: Net.connectionName !== "" ? Net.connectionName
                            : Net.busy ? "Connecting…" : "Not connected"
                        font.bold: true
                        font.pixelSize: Theme.fontSize + 1
                    }
                    Label {
                        visible: text !== ""
                        opacity: 0.6
                        text: Net.wiredUp ? `Ethernet (${Net.iface})` + (Net.wiredDevice.linkSpeed > 0 ? ` · ${Net.wiredDevice.linkSpeed} Mb/s` : "")
                            : Net.hotspotOn ? "Sharing a hotspot"
                            : Net.wifiUp ? `Wi-Fi · ${Math.round(Net.strength(Net.wifiNetwork) * 100)}% signal`
                            : ""
                    }
                }
            }

            Rectangle {
                visible: details.visible
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.surface
            }

            GridLayout {
                id: details
                visible: Net.iface !== ""
                columns: 2
                columnSpacing: 10
                rowSpacing: 5

                Label {
                    visible: Net.internetText !== ""
                    text: Net.portal ? "󰒄" : Net.noInternet ? "󰖪" : "󰖟"
                    color: Net.portal || Net.noInternet ? Theme.warm : Theme.accent
                }
                Label {
                    visible: Net.internetText !== ""
                    text: Net.internetText
                    color: Net.portal || Net.noInternet ? Theme.warm : Theme.foreground
                }

                Label { visible: Net.ip !== ""; text: "󰩟"; color: Theme.accent }
                Label { visible: Net.ip !== ""; text: Net.ip }

                Label { text: "󰇚"; color: Theme.accent }
                Label { text: Net.formatRate(Net.downRate).padEnd(10) }

                Label { text: "󰕒"; color: Theme.accent }
                Label { text: Net.formatRate(Net.upRate).padEnd(10) }
            }
        }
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
