// The network popup, opened by clicking the bar's network icon (the
// window itself, placement and closing are ui/BarPopup.qml's).
//
// Sections, top to bottom: status (+ captive portal login), Wi-Fi switch,
// hotspot, wired, connection details, Tailscale, then the networks last.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui

BarPopup {
    id: panel
    name: "network"

    // Scanning, speeds and Tailscale polling run while a popup is open.
    onOpenChanged: {
        Net.viewers += open ? 1 : -1;
        if (!open) Net.stopSharing();      // the QR code and password go away
        Net.speedViewers += open ? 1 : -1;
    }
    Component.onDestruction: if (open) { Net.viewers -= 1; Net.speedViewers -= 1; }

    // ---- Copy to clipboard, with a short "copied" note ----

    property string copied: ""
    function copy(text) {
        Quickshell.execDetached(["wl-copy", text]);
        copied = text;
        copiedTimer.restart();
    }
    Timer { id: copiedTimer; interval: 1500; onTriggered: panel.copied = "" }

    // A label: value row; click the value to copy it.
    component CopyRow: RowLayout {
        id: copyRow
        property string label
        property string value
        visible: value !== ""
        Layout.fillWidth: true
        spacing: 8
        Label { text: copyRow.label; opacity: 0.6; Layout.preferredWidth: 64 }
        Label {
            Layout.fillWidth: true
            text: panel.copied === copyRow.value ? "copied 󰄬" : copyRow.value
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.copy(copyRow.value)
            }
        }
    }

    // ---- Contents ----

    // -- Status + airplane mode --
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            text: Net.wiredUp ? "󰀂" : Net.hotspotOn ? "󰀃" : Net.wifiUp ? Net.signalIcon(Net.wifiNetwork) : "󰤮"
            font.pixelSize: Theme.fontSize + 6
            color: Theme.accent
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                text: Net.connectionName !== "" ? Net.connectionName
                    : Net.busy ? "Connecting…" : "Not connected"
                font.bold: true
            }
            Label {
                visible: text !== ""
                text: Net.internetText
                color: Net.portal || Net.noInternet ? Theme.warm : Theme.foreground
                opacity: Net.portal || Net.noInternet ? 1 : 0.6
            }
        }
        // Airplane mode: Wi-Fi + Bluetooth off
        Rectangle {
            implicitWidth: 28
            implicitHeight: 24
            radius: 4
            color: Net.airplane ? Theme.accent : airplaneMouse.containsMouse ? Theme.surface : "transparent"
            Label {
                anchors.centerIn: parent
                text: "󰀝"
                font.pixelSize: Theme.fontSize + 2
                color: Net.airplane ? Theme.background : Theme.foreground
            }
            MouseArea {
                id: airplaneMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Net.setAirplane(!Net.airplane)
            }
        }
    }

    PillButton {
        visible: Net.portal
        text: "Open login page"
        highlighted: true
        onClicked: { Net.openPortal(); panel.close(); }
    }

    // -- Wi-Fi --
    Heading {
        visible: Net.wifiDevice !== null
        text: "Wi-Fi"
        showToggle: true
        checked: Net.wifiEnabled
        toggleEnabled: !Net.wifiBlocked
        onToggled: on => Net.setWifi(on)
    }
    Label {
        visible: Net.wifiBlocked
        text: "Turned off by a hardware switch or key"
        color: Theme.warm
    }


    // -- Hotspot --
    RowLayout {
        visible: Net.hotspotOn
        Layout.fillWidth: true
        Label { text: "󰀃 Sharing a hotspot"; Layout.fillWidth: true }
        PillButton { text: "Stop"; onClicked: Net.stopHotspot() }
    }
    Expander {
        id: hotspotExpander
        visible: Net.wifiDevice !== null && Net.wifiEnabled && !Net.hotspotOn
        title: "Start a hotspot…"
    }
    ColumnLayout {
        visible: hotspotExpander.expanded && hotspotExpander.visible
        Layout.fillWidth: true
        Layout.leftMargin: 14
        spacing: 6
        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Shares this computer's wired connection over Wi-Fi. Wi-Fi disconnects while it's on."
            opacity: 0.6
        }
        Field { id: hotspotSsid; Layout.fillWidth: true; placeholder: "Hotspot name"; text: "NixHotspot" }
        Field {
            id: hotspotPassword
            Layout.fillWidth: true
            placeholder: "Password (8+ characters)"
            password: true
            onAccepted: startHotspot.clicked()
        }
        PillButton {
            id: startHotspot
            text: "Start"
            highlighted: true
            enabled: hotspotSsid.text !== "" && hotspotPassword.text.length >= 8
            onClicked: {
                Net.startHotspot(hotspotSsid.text, hotspotPassword.text);
                hotspotPassword.text = "";
                hotspotExpander.expanded = false;
            }
        }
    }

    // Errors from nmcli (hidden network, hotspot)
    Label {
        visible: Net.actionError !== ""
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: "󰀦 " + Net.actionError
        color: Theme.warm
    }

    // -- Wired --
    Heading { visible: Net.wiredDevice !== null; text: "Wired" }
    Label {
        visible: Net.wiredDevice !== null
        text: !Net.wiredDevice?.hasLink ? "Cable unplugged"
            : Net.wiredUp ? "Connected" + (Net.wiredDevice.linkSpeed > 0 ? " · " + Net.wiredDevice.linkSpeed + " Mb/s" : "")
            : "Cable plugged in, not connected"
        opacity: 0.8
    }

    // -- Details of the current connection --
    Heading { visible: Net.activeDevice !== null; text: "Details" }
    CopyRow { label: "IP"; value: Net.ip }
    CopyRow { label: "Gateway"; value: Net.gateway }
    CopyRow { label: "DNS"; value: Net.dns }
    CopyRow { label: "Device"; value: Net.iface }
    RowLayout {
        visible: Net.activeDevice !== null
        spacing: 8
        Label { text: "Speed"; opacity: 0.6; Layout.preferredWidth: 64 }
        Label { text: "󰇚 " + Net.formatRate(Net.downRate) + "   󰕒 " + Net.formatRate(Net.upRate) }
    }

    // -- Tailscale --
    Heading {
        visible: Net.tailscaleInstalled
        text: "Tailscale"
        showToggle: true
        checked: Net.tailscaleUp
        toggleEnabled: Net.tailscaleState === "Running" || Net.tailscaleState === "Stopped"
        onToggled: on => Net.setTailscale(on)
    }
    Label {
        visible: Net.tailscaleInstalled && !Net.tailscaleUp
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: Net.tailscaleState === "NeedsLogin" ? "Not logged in: run `sudo tailscale up` once."
            : Net.tailscaleState === "Stopped" ? "Off"
            : Net.tailscaleState
        opacity: 0.6
    }
    CopyRow {
        visible: Net.tailscaleUp && value !== ""
        label: "This PC"
        value: Net.tailscaleIp
    }
    ListView {
        visible: Net.tailscaleUp
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 140)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Net.tailscalePeers
        delegate: RowLayout {
            id: peer
            required property var modelData
            width: ListView.view.width
            spacing: 8
            Label {
                text: "●"
                color: peer.modelData.online ? Theme.accent : Theme.surface
            }
            Label { text: peer.modelData.name; Layout.fillWidth: true }
            Label {
                text: panel.copied === peer.modelData.ip ? "copied 󰄬" : peer.modelData.ip
                opacity: 0.7
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.copy(peer.modelData.ip)
                }
            }
        }
    }

    // -- Networks: last, in a box of fixed height, so networks
    // coming and going never move anything else --
    Heading {
        visible: networksBox.visible
        text: "Networks"
    }
    Item {
        id: networksBox
        visible: Net.wifiEnabled && Net.wifiDevice !== null && !Net.hotspotOn
        Layout.fillWidth: true
        // Room for six networks (scrolls past that); while sharing, as tall
        // as the QR code needs.
        Layout.preferredHeight: Net.shareName !== "" ? Math.max(6 * 28, shareCard.implicitHeight) : 6 * 28

        ListView {
            id: list
            visible: Net.shareName === ""
            anchors.fill: parent
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            // ScriptModel compares each new list with the last one and
            // keeps the rows that are still there (with their state, like
            // a half-typed password) instead of rebuilding them all.
            model: ScriptModel { values: Net.networks }
            delegate: NetworkRow {}
        }
        Label {
            anchors.centerIn: parent
            visible: Net.networks.length === 0 && Net.shareName === ""
            text: "Scanning…"
            opacity: 0.6
        }

        // Sharing the connected Wi-Fi (its row's Share button): the QR code
        // for a phone's camera, and the password, hidden until clicked.
        ColumnLayout {
            id: shareCard
            visible: Net.shareName !== ""
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 6
            onVisibleChanged: shownPassword.reveal = false
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "Join " + Net.shareName + ": scan with a phone's camera"
                opacity: 0.8
            }
            Image {
                // At its own size (wifi-qr makes it ~200 px): scaling makes
                // the squares uneven, which cameras read worse.
                Layout.alignment: Qt.AlignHCenter
                source: Net.shareImage ? "file://" + Net.shareImage + "?" + Net.shareSerial : ""
                smooth: false
                cache: false
            }
            Label {
                id: shownPassword
                property bool reveal: false
                visible: Net.sharePassword !== ""
                Layout.alignment: Qt.AlignHCenter
                text: reveal ? "Password: " + Net.sharePassword : "󰈈 Show the password"
                opacity: reveal ? 1 : 0.7
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shownPassword.reveal = !shownPassword.reveal
                }
            }
            PillButton {
                Layout.alignment: Qt.AlignHCenter
                text: "Hide code"
                onClicked: Net.stopSharing()
            }
        }
    }
    // -- Hidden network --
    Expander {
        id: hiddenExpander
        visible: networksBox.visible
        title: "Hidden network…"
    }
    ColumnLayout {
        visible: hiddenExpander.expanded && hiddenExpander.visible
        Layout.fillWidth: true
        Layout.leftMargin: 14
        spacing: 6
        Field { id: hiddenSsid; Layout.fillWidth: true; placeholder: "Network name" }
        Field {
            id: hiddenPassword
            Layout.fillWidth: true
            placeholder: "Password (empty if open)"
            password: true
            onAccepted: joinHidden.clicked()
        }
        PillButton {
            id: joinHidden
            text: "Join"
            highlighted: true
            enabled: hiddenSsid.text !== ""
            onClicked: {
                Net.joinHidden(hiddenSsid.text, hiddenPassword.text);
                hiddenSsid.text = hiddenPassword.text = "";
                hiddenExpander.expanded = false;
            }
        }
    }
}
