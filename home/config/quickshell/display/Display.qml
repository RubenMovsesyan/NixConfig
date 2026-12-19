pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.power
import qs.status

// Screens: the lid, which monitors are on, night light. What the display
// popup (DisplayPanel.qml) shows and does; brightness and the screen's idle
// times stay in Power.qml (the OSD and the idle monitors use them).
//
// The lid: Quickshell decides what closing it does, from the settings:
//   with a monitor plugged in:  laptop screen off (default), suspend, nothing
//   without one, on battery and plugged in separately: suspend then
//     hibernate (default), suspend, hibernate, lock, screen off
// Hyprland reports the lid (hypr/bindings/lid.lua calls `qs ipc call
// display lid closed|open`). While Quickshell runs, it holds logind's
// "handle-lid-switch" inhibitor, so logind leaves the lid to us; if
// Quickshell isn't running, logind's own setting applies (suspend, see
// modules/system/laptop.nix). Settings: ~/.local/state/quickshell/display.json.

Singleton {
    id: display

    // ---- Lid ----

    property bool hasLid: false
    property bool lidClosed: false
    Process {
        running: true
        command: ["sh", "-c", "cat /proc/acpi/button/lid/*/state 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                display.hasLid = text.includes("state:");
                display.lidClosed = text.includes("closed");
            }
        }
    }

    // Take over the lid from logind while Quickshell runs. `tail --pid`
    // waits for Quickshell ($PPID of this sh) to end, so the inhibitor goes
    // away with it even if Quickshell crashes.
    Process {
        running: display.hasLid
        command: ["sh", "-c", "exec systemd-inhibit --what=handle-lid-switch --who=Quickshell "
            + "--why='Lid handled by the display settings' --mode=block tail --pid=$PPID -f /dev/null"]
    }

    // ---- Monitors ----

    // The laptop's own screen: eDP / LVDS / DSI. Remembered, because a
    // screen that is off isn't in Hyprland's list.
    function isInternal(name) { return /^(eDP|LVDS|DSI)/.test(name); }
    readonly property var monitors: Hyprland.monitors.values
    readonly property var externals: monitors.filter(m => !isInternal(m.name))
    readonly property bool hasExternal: externals.length > 0
    property string internalName: ""
    property bool laptopScreenOff: false     // turned off by us (lid closed)
    onMonitorsChanged: {
        const internal = monitors.find(m => isInternal(m.name));
        if (internal) internalName = internal.name;
        // The last monitor unplugged while the lid is closed: act as if the
        // lid had just closed without one.
        if (lidClosed && laptopScreenOff && !hasExternal) {
            laptopScreen(true);
            act(noMonitorAction());
        }
    }

    function laptopScreen(on) {
        if (!internalName) return;
        laptopScreenOff = !on;
        if (on) {
            // Back to the configured rules (hyprland.lua): a reload drops
            // the "disabled" one added below.
            Quickshell.execDetached(["hyprctl", "reload"]);
        } else {
            Quickshell.execDetached(["hyprctl", "eval",
                `hl.monitor({ output = "${internalName}", disabled = true })`]);
        }
    }

    // ---- What closing the lid does ----

    readonly property var dockedOptions: [
        { value: "laptopOff", text: "Laptop screen off", icon: "󰶐" },
        { value: "suspend", text: "Suspend", icon: "󰒲" },
        { value: "nothing", text: "Nothing", icon: "󰍹" },
    ]
    // Hibernating needs a swap partition to resume from (Power.canHibernate).
    readonly property var lidOptions: [
        { value: "suspendThenHibernate", text: "Suspend, then hibernate", icon: "󰤄", hibernate: true },
        { value: "suspend", text: "Suspend", icon: "󰒲" },
        { value: "hibernate", text: "Hibernate", icon: "󰋊", hibernate: true },
        { value: "lock", text: "Lock", icon: "󰌾" },
        { value: "screenOff", text: "Screen off", icon: "󰶐" },
    ].filter(o => !o.hibernate || Power.canHibernate)

    // A choice that needs hibernate, on a machine that can't: suspend.
    function usable(action) {
        return (action === "suspendThenHibernate" || action === "hibernate") && !Power.canHibernate
            ? "suspend" : action;
    }
    function noMonitorAction() {
        return usable(Power.unplugged ? settings.lidBattery : settings.lidAc);
    }
    // What closing the lid would do right now (also `qs ipc call display plan`).
    function plan() {
        return hasExternal ? settings.lidDocked : noMonitorAction();
    }

    property bool screenOffByLid: false
    function act(action) {
        switch (action) {
        case "laptopOff": laptopScreen(false); break;     // with a monitor: only the laptop's
        case "screenOff": screenOff(true); break;         // without: every screen (DPMS)
        case "suspend": Power.suspend(); break;
        case "hibernate": Power.hibernate(); break;
        case "suspendThenHibernate": Quickshell.execDetached(["systemctl", "suspend-then-hibernate"]); break;
        case "lock":
            Power.lock();
            screenOff(true);
            break;
        }
    }
    function screenOff(off) {
        screenOffByLid = off;
        Hyprland.dispatch(`hl.dsp.dpms({ action = "${off ? "off" : "on"}" })`);
    }

    function lid(closed) {
        lidClosed = closed;
        if (closed) {
            if (hasExternal) {
                if (settings.lidDocked !== "nothing") act(settings.lidDocked);
            } else {
                act(noMonitorAction());
            }
        } else {
            if (laptopScreenOff) laptopScreen(true);
            if (screenOffByLid) screenOff(false);
        }
    }

    IpcHandler {
        target: "display"
        function lid(state: string): void { display.lid(state === "closed"); }
        function plan(): string { return display.plan(); }
        // The Displays popup (resolution, scale, arrangement: Monitors.qml).
        function settings(): void { Monitors.open = true; }
        // nightlight.sh calls this after switching night light.
        function refresh(): void { display.refreshNightLight(); }
    }

    // ---- Night light (hyprsunset, toggled by home/bin/nightlight.sh) ----

    property bool nightLight: false
    function refreshNightLight() { nightCheck.running = true; }
    Component.onCompleted: refreshNightLight()
    Process {
        id: nightCheck
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => display.nightLight = code === 0
    }
    function toggleNightLight() { Quickshell.execDetached(["nightlight.sh"]); }

    // ---- Popup ----

    property int viewers: 0
    onViewersChanged: if (viewers > 0) refreshNightLight()

    // ---- Settings ----

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/quickshell/display.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        printErrors: false
        JsonAdapter {
            id: store
            property string lidDocked: "laptopOff"
            property string lidBattery: "suspendThenHibernate"
            property string lidAc: "suspendThenHibernate"
        }
    }
    readonly property QtObject settings: store
}
