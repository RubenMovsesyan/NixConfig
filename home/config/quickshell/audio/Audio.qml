pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

// Everything the audio widget and the volume/brightness OSD know and can
// do. Devices, volumes and apps come from PipeWire (Quickshell's Pipewire
// module); "now playing" from MPRIS; Bluetooth headphone modes and moving
// an app to another output from PipeWire's own tools (pw-dump, wpctl,
// pw-metadata), which the module doesn't cover.

Singleton {
    id: audio

    // ---- Devices ----

    readonly property var sink: Pipewire.defaultAudioSink        // output
    readonly property var source: Pipewire.defaultAudioSource    // microphone

    readonly property var nodes: Pipewire.nodes.values
    function byDescription(a, b) { return deviceName(a).localeCompare(deviceName(b)); }
    // Steady order (by name), so the lists don't jump around.
    readonly property var sinks: nodes.filter(n => n.type === PwNodeType.AudioSink).sort(byDescription)
    readonly property var sources: nodes.filter(n => n.type === PwNodeType.AudioSource).sort(byDescription)
    // Apps playing sound. Order: by app name, then by id (oldest first).
    readonly property var streams: nodes.filter(n => n.type === PwNodeType.AudioOutStream)
        .sort((a, b) => appName(a).localeCompare(appName(b)) || a.id - b.id)

    // PipeWire only sends volumes of objects someone "tracks".
    PwObjectTracker { objects: [audio.sink, audio.source, ...audio.sinks, ...audio.sources, ...audio.streams].filter(n => n) }

    function setDefaultSink(n) { Pipewire.preferredDefaultAudioSink = n; }
    function setDefaultSource(n) { Pipewire.preferredDefaultAudioSource = n; }

    function deviceName(n) { return n?.nickname || n?.description || n?.name || "Unknown"; }
    function appName(n) {
        const p = n?.properties ?? {};
        return p["application.name"] || p["node.name"] || n?.name || "App";
    }
    function isBluetooth(n) { return (n?.name ?? "").startsWith("bluez_"); }

    // A Nerd Font icon for the kind of output / input.
    function sinkIcon(n) {
        const name = n?.name ?? "", form = n?.properties?.["device.form-factor"] ?? "";
        if (isBluetooth(n) || form === "headphone" || form === "headset" || name.includes("Headphone")) return "󰋋";
        if (name.includes("hdmi") || name.includes("HDMI") || name.includes("DisplayPort")) return "󰍹";
        if (name.includes("usb")) return "󰓃";
        return "󰓃";
    }
    function sourceIcon(n) { return isBluetooth(n) ? "󰋎" : "󰍬"; }

    // ---- Volume ----

    // Volume can go up to 150% when "boost" is on (quiet sources); 100%
    // otherwise. Saved in ~/.local/state/quickshell/audio.json.
    readonly property bool boost: settings.boost
    function setBoost(on) { settings.boost = on; }
    onBoostChanged: if (!boost) clampAll()    // also when the file changes
    readonly property real maxVolume: boost ? 1.5 : 1.0

    function volume(n) { return n?.audio?.volume ?? 0; }
    function muted(n) { return n?.audio?.muted ?? false; }
    function setVolume(n, v) {
        if (!n?.audio) return;
        n.audio.volume = Math.max(0, Math.min(maxVolume, v));
        if (v > 0 && n.audio.muted) n.audio.muted = false;
    }
    function changeVolume(n, delta) { setVolume(n, volume(n) + delta); }
    function toggleMute(n) { if (n?.audio) n.audio.muted = !n.audio.muted; }
    function clampAll() { for (const n of [sink, ...sinks]) if (volume(n) > 1) setVolume(n, 1); }

    function volumeIcon(n) {
        if (muted(n)) return "󰝟";
        const v = volume(n);
        return v <= 0 ? "󰕿" : v < 0.34 ? "󰕿" : v < 0.67 ? "󰖀" : "󰕾";
    }
    function percent(n) { return Math.round(volume(n) * 100); }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/quickshell/audio.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // A missing file is fine: it's written on the first change (the
        // folder is made below).
        printErrors: false
        Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/quickshell"])
        JsonAdapter {
            id: settings
            property bool boost: false
        }
    }

    // ---- Microphone level (only measured while someone looks) ----

    property int viewers: 0       // open popups
    PwNodePeakMonitor {
        id: micPeak
        node: audio.source
        enabled: audio.viewers > 0 && audio.source !== null
    }
    readonly property real micLevel: micPeak.peak

    // ---- Bluetooth headphones: high quality vs headset (with mic) ----
    //
    // A Bluetooth device's "profile": A2DP = good sound, no mic; HFP/HSP
    // ("headset") = mic works, phone-call sound quality. Read from pw-dump
    // (PipeWire's JSON dump), set with wpctl.

    property var btProfiles: []      // [{ index, name, description }] of the output's device
    property int btProfile: -1       // index of the active one
    property int btDeviceId: -1
    readonly property bool sinkIsBluetooth: isBluetooth(sink)
    readonly property var qualityProfile: btProfiles.find(p => p.name.startsWith("a2dp")) ?? null
    readonly property var headsetProfile: btProfiles.find(p => p.name.startsWith("headset")) ?? null
    readonly property bool headsetMode: headsetProfile !== null && btProfile === headsetProfile.index

    function refreshBluetooth() {
        const id = Number(sink?.properties?.["device.id"] ?? -1);
        if (!sinkIsBluetooth || id < 0) { btProfiles = []; btProfile = -1; btDeviceId = -1; return; }
        btDeviceId = id;
        pwDump.command = ["pw-dump", String(id)];
        pwDump.running = true;
    }
    function setBluetoothProfile(p) {
        if (!p || btDeviceId < 0) return;
        Quickshell.execDetached(["wpctl", "set-profile", String(btDeviceId), String(p.index)]);
        btProfile = p.index;
        btRefreshLater.restart();
    }
    onSinkChanged: refreshBluetooth()
    onViewersChanged: if (viewers > 0) refreshBluetooth()
    Timer { id: btRefreshLater; interval: 1500; onTriggered: audio.refreshBluetooth() }

    Process {
        id: pwDump
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const dev = JSON.parse(text).find(o => o.id === audio.btDeviceId);
                    const params = dev?.info?.params ?? {};
                    audio.btProfiles = (params.EnumProfile ?? [])
                        .filter(p => p.available !== "no" && p.name !== "off")
                        .map(p => ({ index: p.index, name: p.name, description: p.description }));
                    audio.btProfile = params.Profile?.[0]?.index ?? -1;
                } catch (e) {
                    audio.btProfiles = [];
                }
            }
        }
    }

    // ---- Moving an app to another output ----

    // PipeWire's "target.object" setting for a stream: where it should play.
    // WirePlumber moves it right away and remembers it for that app.
    function moveStream(stream, n) {
        Quickshell.execDetached(["pw-metadata", String(stream.id), "target.object", n.name, "Spa:String"]);
    }
    // The output a stream plays on: the sink its link goes to.
    function streamTarget(stream) {
        const links = Pipewire.links.values.filter(l => l.source?.id === stream?.id);
        return links.find(l => l.target?.type === PwNodeType.AudioSink)?.target ?? null;
    }

    // ---- Now playing (MPRIS: Spotify, browsers, mpv, ...) ----

    readonly property var players: Mpris.players.values
    // The player to show: one that's playing, else the last one we showed.
    property var chosenPlayer: null
    readonly property var player: players.find(p => p.isPlaying)
        ?? (players.includes(chosenPlayer) ? chosenPlayer : players[0] ?? null)
    onPlayerChanged: if (player) chosenPlayer = player
    function nextPlayer() {
        if (players.length < 2) return;
        const i = players.indexOf(player);
        chosenPlayer = players[(i + 1) % players.length];
    }

    // ---- Commands from keyboard shortcuts (qs ipc call audio ...) ----
    //
    // The volume/brightness keys call these, so the OSD shows and the
    // boost limit is respected. Try one: `qs ipc call audio up`.

    signal osd(string kind)    // "volume", "mic", "brightness": show the OSD

    IpcHandler {
        target: "audio"
        function up(): void { audio.changeVolume(audio.sink, 0.05); audio.osd("volume"); }
        function down(): void { audio.changeVolume(audio.sink, -0.05); audio.osd("volume"); }
        function mute(): void { audio.toggleMute(audio.sink); audio.osd("volume"); }
        function micMute(): void { audio.toggleMute(audio.source); audio.osd("mic"); }
    }

    // ---- Brightness (laptop screens: brightnessctl) ----

    property real brightness: -1     // 0..1, -1 = no backlight / unknown
    IpcHandler {
        target: "brightness"
        function up(): void { audio.setBrightness("5%+"); }
        function down(): void { audio.setBrightness("5%-"); }
    }
    function setBrightness(change) {
        brightnessctl.command = ["brightnessctl", "-m", "set", change];
        brightnessctl.running = true;
    }
    Process {
        id: brightnessctl
        stdout: StdioCollector {
            // -m: machine-readable, e.g. "intel_backlight,backlight,512,40%,1280"
            onStreamFinished: {
                const m = text.trim().split(",");
                if (m.length >= 4) {
                    audio.brightness = parseInt(m[3]) / 100;
                    audio.osd("brightness");
                }
            }
        }
    }
}
