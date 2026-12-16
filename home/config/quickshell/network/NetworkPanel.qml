// The network popup, opened by clicking the bar's network icon. It's a
// small layer-shell window (like the bar) placed under the icon. Clicking
// outside it, clicking the icon again or pressing Escape closes it.
//
// Sections, top to bottom: status (+ captive portal login), Wi-Fi switch,
// networks, hidden network, hotspot, wired, connection details, Tailscale.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

PanelWindow {
    id: panel

    required property Item anchorItem   // the bar icon it opens from
    property bool open: false
    function toggle() { open = !open; }
    function close() { open = false; }

    // ---- Window: under the bar, right edge lined up with the icon ----

    screen: anchorItem.QsWindow.window?.screen ?? null
    visible: open
    color: "transparent"
    implicitWidth: 340
    implicitHeight: card.implicitHeight

    anchors.top: true
    anchors.right: true
    exclusiveZone: 0                     // placed below the bar, reserves nothing
    margins.top: 6
    property real rightMargin: 6
    margins.right: rightMargin

    WlrLayershell.namespace: "quickshell-network"
    WlrLayershell.layer: WlrLayer.Overlay
    // Keyboard: take it for a moment when opening (so Escape works right
    // away), then only when clicked, so the rest of the desktop keeps it.
    property bool grabKeys: false
    WlrLayershell.keyboardFocus: grabKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    Timer { id: grabKeysTimer; interval: 200; onTriggered: panel.grabKeys = false }

    onOpenChanged: {
        if (open) {
            // Center the popup under the icon (bar coordinates = screen's).
            const bar = anchorItem.QsWindow.window;
            const center = anchorItem.mapToItem(bar.contentItem, anchorItem.width / 2, 0).x;
            rightMargin = Math.max(6, bar.width - center - implicitWidth / 2);
            grabKeys = true;
            grabKeysTimer.restart();
        }
        Net.viewers += open ? 1 : -1;
        Net.speedViewers += open ? 1 : -1;
    }
    Component.onDestruction: if (open) { Net.viewers -= 1; Net.speedViewers -= 1; }

    // Clicking anywhere outside the popup and the bar closes it.
    HyprlandFocusGrab {
        active: panel.open
        windows: [panel, panel.anchorItem.QsWindow.window]
        onCleared: panel.close()
    }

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

    // A section title with an optional switch on the right.
    component Heading: RowLayout {
        id: heading
        property string text
        property bool showToggle: false
        property bool checked: false
        property bool toggleEnabled: true
        signal toggled(bool on)
        Layout.fillWidth: true
        Layout.topMargin: 6
        Label { text: heading.text; font.bold: true; Layout.fillWidth: true }
        Toggle {
            visible: heading.showToggle
            checked: heading.checked
            enabled: heading.toggleEnabled
            onToggled: on => heading.toggled(on)
        }
    }

    // An "Other network…" style line that opens a small form below it.
    component Expander: Label {
        id: expander
        property bool expanded: false
        property string title
        text: (expanded ? "󰅀 " : "󰅂 ") + title
        opacity: 0.8
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: expander.expanded = !expander.expanded
        }
    }

    // ---- Contents ----

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: panel.close()

        Rectangle {
            id: card
            width: parent.width
            implicitHeight: content.implicitHeight + 24
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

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
                    Layout.preferredHeight: 6 * 28    // room for six networks; scrolls past that

                    ListView {
                        id: list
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
                        visible: Net.networks.length === 0
                        text: "Scanning…"
                        opacity: 0.6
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
        }
    }
}
