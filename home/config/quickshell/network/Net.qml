pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.status

// Everything the network widget knows and can do, in one place, so the bar
// icon and the popup (one of each per screen) share it. Most of it comes
// from NetworkManager through Quickshell.Networking; IP details come from
// nmcli, speeds from the kernel's byte counters, Tailscale from its CLI.
//
// Things that only matter while someone is looking (Wi-Fi scanning, speed,
// Tailscale polling) run only while a popup or tooltip asks for them:
// see `viewers` and `speedViewers`.

Singleton {
    id: net

    // ---- Devices and the current connection ----

    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: devices.find(d => d.type === DeviceType.Wired && d.hasLink)
        ?? devices.find(d => d.type === DeviceType.Wired) ?? null

    readonly property bool wiredUp: wiredDevice?.connected ?? false
    readonly property bool wifiUp: wifiDevice?.connected ?? false
    readonly property var wifiNetwork: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property var activeDevice: wiredUp ? wiredDevice : wifiUp ? wifiDevice : null
    readonly property string iface: activeDevice?.name ?? ""

    // Hotspot: the Wi-Fi card is the access point instead of a client.
    readonly property bool hotspotOn: wifiDevice !== null && wifiDevice.mode === WifiDeviceMode.AccessPoint

    // Anything in the middle of connecting or disconnecting.
    readonly property bool busy: (wifiDevice?.state === ConnectionState.Connecting)
        || (wifiDevice?.networks.values.some(n => n.stateChanging) ?? false)

    // A short name for the current connection ("Wired", "TestNet", "").
    readonly property string connectionName: wiredUp ? "Wired"
        : hotspotOn ? "Hotspot"
        : wifiNetwork?.name ?? ""

    // ---- Internet check (NetworkManager's connectivity check) ----

    readonly property int connectivity: Networking.connectivity
    readonly property bool portal: activeDevice !== null && connectivity === NetworkConnectivity.Portal
    readonly property bool noInternet: activeDevice !== null && !hotspotOn
        && (connectivity === NetworkConnectivity.Limited || connectivity === NetworkConnectivity.None)
    readonly property string internetText: portal ? "Sign-in page (captive portal)"
        : noInternet ? "No internet"
        : connectivity === NetworkConnectivity.Full ? "Internet OK"
        : ""
    // Opening any plain-http page in a captive portal shows its login page;
    // this is the page NetworkManager's check uses.
    function openPortal() {
        Quickshell.execDetached(["xdg-open", "http://nmcheck.gnome.org/check_network_status.txt"]);
    }

    // ---- Wi-Fi networks ----

    // NetworkManager gives strength as 0..1 or 0..100; make it 0..1.
    function strength(network) {
        const s = network?.signalStrength ?? 0;
        return s > 1 ? s / 100 : s;
    }
    readonly property var signalIcons: ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
    function signalIcon(network) { return signalIcons[bars(network)]; }

    function secured(network) {
        if (!network) return false;
        return network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe;
    }
    // Enterprise (work/university) Wi-Fi needs a username too: not handled
    // here, use nmtui for those.
    function enterprise(network) {
        if (!network) return false;
        return [WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.Wpa3SuiteB192,
                WifiSecurityType.Leap, WifiSecurityType.DynamicWep].includes(network.security);
    }

    // Visible networks: the current one first, then saved ones, then by
    // signal. Signal counts in steps (the icon's bars), not exact values,
    // which wobble all the time: rows only move when a bar changes. Same
    // bars: alphabetical.
    function bars(network) { return Math.min(signalIcons.length - 1, Math.floor(strength(network) * signalIcons.length)); }
    readonly property var networks: (wifiDevice?.networks.values ?? [])
        .filter(n => n.name !== "")
        .sort((a, b) => (b.connected - a.connected) || (b.known - a.known)
                        || (bars(b) - bars(a)) || a.name.localeCompare(b.name))

    // Why the last attempt to join each network failed, by network name.
    property var failures: ({})
    readonly property var failureText: ({
        [ConnectionFailReason.NoSecrets]: "Wrong or missing password",
        [ConnectionFailReason.WifiAuthTimeout]: "Timed out signing in (wrong password?)",
        [ConnectionFailReason.WifiClientFailed]: "Couldn't connect",
        [ConnectionFailReason.WifiClientDisconnected]: "Disconnected while connecting",
        [ConnectionFailReason.WifiNetworkLost]: "Network went out of range",
        [ConnectionFailReason.Unknown]: "Connection failed"
    })
    function setFailure(name, text) {
        const f = Object.assign({}, failures);
        if (text === "") delete f[name]; else f[name] = text;
        failures = f;   // assign a new object so bindings notice
    }

    // Listen to every network's "connection failed" signal (Variants makes
    // one listener per network and removes it when the network goes away).
    Variants {
        model: net.wifiDevice?.networks.values ?? []
        Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) {
                const text = net.failureText[reason] ?? "Connection failed";
                net.setFailure(modelData.name, text);
                net.notify("󰖪", "Couldn't join " + modelData.name + ": " + text, true);
            }
        }
    }

    function join(network, password) {
        setFailure(network.name, "");
        if (password !== undefined && password !== "") network.connectWithPsk(password);
        else network.connect();
    }
    function leave(network) { network.disconnect(); }

    // ---- Sharing the connected Wi-Fi as a QR code (home/bin/wifi-qr) ----
    property string shareName: ""      // the network being shown, "" = none
    property string sharePassword: ""
    property string shareImage: ""
    property int shareSerial: 0        // a new picture (the Image reloads)
    function share() { shareProc.running = true; }
    function stopSharing() {
        if (shareImage) Quickshell.execDetached(["rm", "-f", shareImage]);
        shareName = ""; sharePassword = ""; shareImage = "";
    }
    Process {
        id: shareProc
        command: ["wifi-qr", net.wifiDevice?.name ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n");
                if (l.length < 3 || !l[2]) return;
                net.shareName = l[0]; net.sharePassword = l[1]; net.shareImage = l[2];
                net.shareSerial++;
            }
        }
        onExited: code => { if (code !== 0) Status.show("󰖪", "Couldn't read the Wi-Fi password", true); }
    }
    function forget(network) { setFailure(network.name, ""); network.forget(); }

    // ---- nmcli: hidden networks and hotspot ----

    property string actionError: ""   // last nmcli error, shown in the popup

    function joinHidden(ssid, password) {
        const cmd = ["nmcli", "device", "wifi", "connect", ssid];
        if (password !== "") cmd.push("password", password);
        cmd.push("hidden", "yes");
        runNmcli(cmd);
    }
    // NetworkManager names the hotspot connection "Hotspot". Passwords need
    // 8+ characters (WPA2).
    function startHotspot(ssid, password) {
        runNmcli(["nmcli", "device", "wifi", "hotspot", "ssid", ssid, "password", password]);
    }
    function stopHotspot() { runNmcli(["nmcli", "connection", "down", "Hotspot"]); }

    function runNmcli(cmd) {
        actionError = "";
        nmcli.command = cmd;
        nmcli.running = true;
    }
    Process {
        id: nmcli
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") net.actionError = text.trim().replace(/^Error: /, "")
        }
    }

    // ---- Wi-Fi radio, airplane mode ----

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiBlocked: !Networking.wifiHardwareEnabled   // hardware switch / BIOS
    function setWifi(on) { Networking.wifiEnabled = on; }

    // Airplane mode: Wi-Fi and Bluetooth both off.
    readonly property var bluetooth: Bluetooth.defaultAdapter
    readonly property bool airplane: !wifiEnabled && !(bluetooth?.enabled ?? false)
    function setAirplane(on) {
        Networking.wifiEnabled = !on;
        if (bluetooth) bluetooth.enabled = !on;
    }

    // ---- Who is looking (popups, tooltips) ----

    property int viewers: 0        // open popups: scanning, Tailscale, details
    property int speedViewers: 0   // open popups + hovered tooltips: speed

    // Ask the Wi-Fi card to scan only while a popup is open.
    Binding {
        target: net.wifiDevice
        property: "scannerEnabled"
        value: net.viewers > 0
        when: net.wifiDevice !== null
    }

    // ---- Details: IP address, gateway, DNS (nmcli) ----

    property string ip: ""
    property string gateway: ""
    property string dns: ""

    function refreshDetails() {
        if (iface === "") { ip = gateway = dns = ""; return; }
        details.command = ["nmcli", "-t", "-g", "IP4.ADDRESS,IP4.GATEWAY,IP4.DNS", "device", "show", iface];
        details.running = true;
    }
    Timer { id: detailsDelay; interval: 2000; onTriggered: net.refreshDetails() }   // DHCP takes a moment
    onViewersChanged: if (viewers > 0) refreshDetails()

    Process {
        id: details
        stdout: StdioCollector {
            onStreamFinished: {
                // One line per field; several values are joined with " | ".
                const lines = text.split("\n");
                net.ip = (lines[0] ?? "").split(" | ")[0].replace(/\/\d+$/, "");
                net.gateway = lines[1] ?? "";
                net.dns = (lines[2] ?? "").split(" | ").join(", ");
            }
        }
    }

    // ---- Speed: bytes per second, from /sys/class/net/<iface>/statistics ----

    property real downRate: -1   // -1: not measured yet
    property real upRate: -1
    property real lastRx: -1
    property real lastTx: -1


    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: net.speedViewers > 0 && net.iface !== ""
        onRunningChanged: if (!running) net.lastRx = net.lastTx = net.downRate = net.upRate = -1
        onTriggered: {
            counters.command = ["cat", `/sys/class/net/${net.iface}/statistics/rx_bytes`,
                                       `/sys/class/net/${net.iface}/statistics/tx_bytes`];
            counters.running = true;
        }
    }
    Process {
        id: counters
        stdout: StdioCollector {
            onStreamFinished: {
                const [rx, tx] = text.trim().split("\n").map(Number);
                if (net.lastRx >= 0) {
                    net.downRate = Math.max(0, rx - net.lastRx);
                    net.upRate = Math.max(0, tx - net.lastTx);
                }
                net.lastRx = rx;
                net.lastTx = tx;
            }
        }
    }

    function formatRate(bytes) {
        if (bytes < 0) return "…";
        const units = ["B/s", "KB/s", "MB/s", "GB/s"];
        let i = 0;
        while (bytes >= 1000 && i < units.length - 1) { bytes /= 1000; i++; }
        return (i === 0 ? bytes.toFixed(0) : bytes.toFixed(1)) + " " + units[i];
    }

    // ---- Tailscale (`tailscale status --json`) ----

    property bool tailscaleInstalled: false
    property string tailscaleState: ""   // Running, Stopped, NeedsLogin, ...
    property string tailscaleIp: ""
    property var tailscalePeers: []      // { name, ip, online, os }
    readonly property bool tailscaleUp: tailscaleState === "Running"

    function refreshTailscale() { tsStatus.running = true; }
    // `tailscale up/down` without sudo works because the system config makes
    // me the Tailscale "operator" (modules/system/networking.nix).
    function setTailscale(on) {
        tsSwitch.command = ["tailscale", on ? "up" : "down"];
        tsSwitch.running = true;
    }

    Timer {
        interval: 5000
        repeat: true
        triggeredOnStart: true
        running: net.viewers > 0
        onTriggered: net.refreshTailscale()
    }
    Component.onCompleted: refreshTailscale()

    Process {
        id: tsStatus
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    net.tailscaleInstalled = true;
                    net.tailscaleState = s.BackendState ?? "";
                    net.tailscaleIp = s.Self?.TailscaleIPs?.[0] ?? "";
                    net.tailscalePeers = Object.values(s.Peer ?? {})
                        .map(p => ({ name: p.HostName, ip: p.TailscaleIPs?.[0] ?? "", online: p.Online, os: p.OS }))
                        .sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name));
                } catch (e) {
                    net.tailscaleState = "";
                }
            }
        }
    }
    Process {
        id: tsSwitch
        onExited: net.refreshTailscale()
    }

    // ---- Messages (the pill that slides out from the clock) ----

    // Not while a popup is open: the change is already on screen there.
    function notify(icon, text, warn) {
        if (viewers > 0) return;
        Status.show(icon, text, warn);
    }

    // Wait until things settle after login before notifying, and wait a
    // moment after each change so a quick drop-and-reconnect isn't noisy.
    property bool notifyReady: false
    Timer { interval: 5000; running: true; onTriggered: { net.notifyReady = true; net.lastNotified = net.connectionName; } }
    property string lastNotified: ""
    // (QML allows one handler per signal, so the reactions to changes of the
    // connection are collected here.)
    onIfaceChanged: {
        lastRx = lastTx = downRate = upRate = -1;   // speeds start over
        refreshDetails();
    }
    onConnectionNameChanged: {
        detailsDelay.restart();
        if (notifyReady) notifyDelay.restart();
    }
    Timer {
        id: notifyDelay
        interval: 1500
        onTriggered: {
            const now = net.connectionName, before = net.lastNotified;
            if (now === before) return;
            if (now === "") net.notify("󰖪", "Disconnected from " + before);
            else net.notify("󰖩", "Connected to " + now);
            net.lastNotified = now;
        }
    }
    onPortalChanged: if (notifyReady && portal)
        notify("󰖟", connectionName + " needs a sign-in: click the network icon", true)
}
