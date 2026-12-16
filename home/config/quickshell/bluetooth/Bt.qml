pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Everything the Bluetooth widget knows and can do, shared by the bar icon
// and the popup (one of each per screen). It all comes from BlueZ, Linux's
// Bluetooth service, through Quickshell.Bluetooth.

Singleton {
    id: bt

    // ---- The adapter (this computer's Bluetooth) ----

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool present: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    // Blocked: airplane mode (rfkill) or a hardware key.
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property bool switching: adapter?.state === BluetoothAdapterState.Enabling
        || adapter?.state === BluetoothAdapterState.Disabling
    function setEnabled(on) { if (adapter) adapter.enabled = on; }

    // Visible to other devices (so a phone can find this computer). BlueZ
    // turns it off by itself after `discoverableTimeout` seconds.
    readonly property bool visibleToOthers: adapter?.discoverable ?? false
    function setVisible(on) {
        if (!adapter) return;
        adapter.discoverableTimeout = 180;
        adapter.discoverable = on;
    }

    // ---- Devices ----

    readonly property var devices: adapter?.devices.values ?? []

    function byName(a, b) { return a.name.localeCompare(b.name); }

    // My devices: paired ones, in a steady order (by name) so nothing moves
    // when one connects or disconnects.
    readonly property var myDevices: devices.filter(d => d.paired).sort(byName)
    readonly property var connected: myDevices.filter(d => d.connected)

    // New devices found by searching. A device without a name of its own is
    // shown by its address (like 4C-1A-...): hidden unless `showUnnamed`.
    property bool showUnnamed: false
    function named(d) { return d.deviceName !== "" && d.deviceName !== d.address.replace(/:/g, "-"); }
    readonly property var newDevices: devices
        .filter(d => !d.paired && (showUnnamed || named(d)))
        .sort(byName)
    readonly property int hiddenCount: devices.filter(d => !d.paired && !named(d)).length

    // Anything connecting or pairing right now.
    readonly property bool busy: devices.some(d => d.pairing
        || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting)

    // ---- Device details ----

    // Battery as 0..100, or -1 when the device doesn't report it.
    function battery(d) {
        if (!d?.batteryAvailable) return -1;
        return Math.round(d.battery > 1 ? d.battery : d.battery * 100);
    }
    readonly property int lowBattery: 15
    readonly property bool anyLowBattery: connected.some(d => battery(d) >= 0 && battery(d) < lowBattery)

    function batteryIcon(percent) {
        const icons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.min(9, Math.floor(percent / 10))];
    }

    // BlueZ tells the kind of device with an icon name; these are the Nerd
    // Font look-alikes.
    function typeIcon(d) {
        const icon = d?.icon ?? "";
        if (icon.startsWith("audio-head")) return "󰋋";     // headset, headphones
        if (icon === "audio-card") return "󰓃";             // speaker
        if (icon === "input-mouse") return "󰍽";
        if (icon === "input-keyboard") return "󰌌";
        if (icon === "input-gaming") return "󰊴";
        if (icon === "input-tablet") return "󰓶";
        if (icon === "phone") return "󰏲";
        if (icon === "computer") return "󰟀";
        if (icon.startsWith("camera")) return "󰄀";
        if (icon === "printer") return "󰐪";
        if (icon === "video-display") return "󰍹";
        return "󰂯";
    }

    // ---- Actions ----

    // What we asked for, by device address, to tell failures apart from a
    // device simply going away: "pair" or "connect".
    property var pending: ({})
    // Why the last attempt failed, by device address.
    property var failures: ({})

    function setIn(mapName, key, value) {
        const m = Object.assign({}, bt[mapName]);
        if (value === "") delete m[key]; else m[key] = value;
        bt[mapName] = m;   // a new object, so bindings notice
    }

    function connect(d) {
        setIn("failures", d.address, "");
        setIn("pending", d.address, "connect");
        d.connect();
    }
    function disconnect(d) { d.disconnect(); }
    // New device: pair, trust (so it reconnects by itself), then connect
    // (done in onPairedChanged below once pairing worked).
    //
    // "Pairable" first: without it BlueZ pairs but doesn't keep the pairing
    // (no bond), and the device is forgotten as soon as it disconnects.
    // BlueZ only turns it on by itself while a pairing helper ("agent", like
    // bluetoothctl or Blueman) runs, and we don't run one. It turns itself
    // off again after pairableTimeout seconds.
    function pairAndConnect(d) {
        console.info("Bluetooth: pairing with", d.name, d.address);
        setIn("failures", d.address, "");
        setIn("pending", d.address, "pair");
        if (adapter && !adapter.pairable) {
            adapter.pairableTimeout = 120;
            adapter.pairable = true;
        }
        d.trusted = true;
        d.pair();
    }
    function cancelPair(d) { setIn("pending", d.address, ""); d.cancelPair(); }
    function forget(d) { setIn("failures", d.address, ""); d.forget(); }
    function setTrusted(d, on) { d.trusted = on; }
    function rename(d, name) { d.name = name; }

    // ---- Searching for new devices ----

    // Searching slows other Bluetooth traffic (audio can stutter), so it
    // only runs when asked, and stops by itself.
    readonly property bool searching: adapter?.discovering ?? false
    readonly property int searchSeconds: 30
    property int searchLeft: 0
    function search(on) {
        if (!adapter) return;
        adapter.discovering = on;
        searchLeft = on ? searchSeconds : 0;
    }
    Timer {
        interval: 1000
        repeat: true
        running: bt.searching && bt.searchLeft > 0
        onTriggered: if (--bt.searchLeft <= 0) bt.search(false)
    }

    // ---- Who is looking (popups) ----

    property int viewers: 0
    // Closing the last popup stops a search.
    onViewersChanged: if (viewers === 0 && searching) search(false)

    // ---- Following each device: results of our actions, notifications ----

    Variants {
        model: bt.devices
        Connections {
            id: watcher
            required property var modelData
            readonly property var d: modelData
            target: modelData
            property bool lowNotified: false

            function onPairedChanged() {
                console.info("Bluetooth:", d.name, d.paired ? "paired" : "no longer paired");
                if (d.paired && bt.pending[d.address] === "pair") {
                    pairCheck.stop();
                    bt.connect(d);
                }
            }
            function onPairingChanged() {
                // `pairing` ends when BlueZ answers; whether it worked shows
                // in `paired`, which can arrive a moment later. So check a
                // little after.
                if (!d.pairing && bt.pending[d.address] === "pair") pairCheck.restart();
            }
            property Timer pairCheck: Timer {
                interval: 4000
                onTriggered: {
                    const d = watcher.d;
                    if (d.paired || bt.pending[d.address] !== "pair") return;
                    console.warn("Bluetooth: pairing with", d.name, "failed");
                    bt.setIn("pending", d.address, "");
                    bt.setIn("failures", d.address, "Pairing failed (is it in pairing mode?)");
                    bt.notify("Couldn't pair " + d.name,
                        "Put it in pairing mode and try again. If it shows or asks for a code, pair it once with bluetoothctl.");
                }
            }
            function onStateChanged() {
                if (d.state === BluetoothDeviceState.Connected) {
                    if (bt.pending[d.address]) bt.setIn("pending", d.address, "");
                } else if (d.state === BluetoothDeviceState.Disconnected && bt.pending[d.address] === "connect") {
                    console.warn("Bluetooth: connecting to", d.name, "failed");
                    bt.setIn("pending", d.address, "");
                    bt.setIn("failures", d.address, "Couldn't connect (off or out of range?)");
                }
            }
            function onConnectedChanged() {
                if (!bt.notifyReady) return;
                bt.notify(d.connected ? "Connected" : "Disconnected", d.name);
                lowNotified = false;
            }
            function onBatteryChanged() {
                const b = bt.battery(d);
                if (d.connected && b >= 0 && b < bt.lowBattery && !lowNotified) {
                    lowNotified = true;
                    bt.notify("Low battery: " + d.name, b + "% left");
                }
            }
        }
    }

    // ---- Notifications (notify-send, shown by mako) ----

    // Not right after login (devices reconnecting), and not while a popup
    // is open (the change is on screen already, and the notification would
    // land on top of the popup).
    property bool notifyReady: false
    Timer { interval: 8000; running: true; onTriggered: bt.notifyReady = true }

    function notify(summary, body) {
        if (viewers > 0) return;
        Quickshell.execDetached(["notify-send", "-a", "Bluetooth", "-i", "bluetooth", summary, body ?? ""]);
    }
}
