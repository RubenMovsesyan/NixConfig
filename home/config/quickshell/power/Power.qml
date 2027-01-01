pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import qs.status

// Everything the power icon, its popup and the OSD know and do: battery
// (UPower), power profiles (power-profiles-daemon), charge limit (sysfs,
// made writable for admins in modules/system/laptop.nix), screen and
// keyboard brightness (brightnessctl), idle actions (Quickshell's idle
// monitors: dim, screen off, suspend), session actions (systemctl,
// Hyprland), low-battery notifications and automatic power saver.
// Settings are saved in ~/.local/state/quickshell/power.json.

Singleton {
    id: power

    // ---- Battery ----

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    // (Not named onBattery: QML reads on + capital letter as a signal handler.)
    readonly property bool unplugged: UPower.onBattery
    // percentage: 0..1 (or 0..100 on some versions): make it 0..100
    readonly property real percent: !battery ? 0
        : battery.percentage > 1 ? battery.percentage : battery.percentage * 100
    readonly property int chargeState: battery?.state ?? UPowerDeviceState.Unknown
    readonly property bool charging: chargeState === UPowerDeviceState.Charging
    readonly property bool full: chargeState === UPowerDeviceState.FullyCharged
    // plugged in but not charging (held at the charge limit)
    readonly property bool held: chargeState === UPowerDeviceState.PendingCharge
    readonly property real watts: Math.abs(battery?.changeRate ?? 0)
    readonly property bool low: hasBattery && !charging && percent <= 20
    readonly property bool critical: hasBattery && !charging && percent <= 10

    readonly property var levelIcons: ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    readonly property var chargingIcons: ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
    function pick(icons, p) { return icons[Math.min(icons.length - 1, Math.floor(p / (100 / icons.length)))]; }
    // The bar icon: battery level / charging, or a power icon without battery.
    readonly property string icon: !hasBattery ? "󰐥"
        : full ? "󰂅"
        : charging ? pick(chargingIcons, percent)
        : held ? "󰚥"
        : pick(levelIcons, percent)

    readonly property string stateText: !hasBattery ? "Plugged in"
        : full ? "Full"
        : charging ? "Charging"
        : held ? "Plugged in, not charging"
        : "On battery"

    // "2 h 10 min"
    function duration(seconds) {
        if (!seconds || seconds <= 0) return "";
        const m = Math.round(seconds / 60), h = Math.floor(m / 60);
        return h > 0 ? `${h} h ${m % 60} min` : `${m} min`;
    }
    readonly property string timeText: !hasBattery ? ""
        : charging && battery.timeToFull > 0 ? duration(battery.timeToFull) + " to full"
        : !charging && !held && !full && battery.timeToEmpty > 0 ? duration(battery.timeToEmpty) + " left"
        : ""

    // Details read from /sys (cycles, design capacity), refreshed when the
    // popup opens.
    property int cycles: -1
    property real designWh: 0
    readonly property real fullWh: battery?.energyCapacity ?? 0
    readonly property real health: (battery?.healthSupported ?? false) ? battery.healthPercentage
        : designWh > 0 ? fullWh / designWh * 100 : -1
    readonly property string sysBattery: hasBattery ? "/sys/class/power_supply/" + battery.nativePath : ""

    Process {
        id: details
        command: ["sh", "-c", `cat ${power.sysBattery}/cycle_count 2>/dev/null || echo -1; cat ${power.sysBattery}/energy_full_design 2>/dev/null || echo 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                power.cycles = parseInt(l[0]);
                power.designWh = parseInt(l[1] ?? 0) / 1e6;    // µWh -> Wh
            }
        }
    }

    // Battery history for the graph: UPower keeps it (also across reboots).
    // [{ t: unix seconds, v: percent, charging: bool }], oldest first.
    property var history: []
    readonly property int historyHours: 6
    Process {
        id: historyProc
        command: ["busctl", "--system", "--json=short", "call", "org.freedesktop.UPower",
            "/org/freedesktop/UPower/devices/battery_" + (power.battery?.nativePath ?? ""),
            "org.freedesktop.UPower.Device", "GetHistory", "suu", "charge", String(power.historyHours * 3600), "200"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // (time, value, state); state 1 = charging
                    power.history = JSON.parse(text).data[0]
                        .map(r => ({ t: r[0], v: r[1], charging: r[2] === 1 }))
                        .filter(r => r.t > 0)
                        .sort((a, b) => a.t - b.t);
                } catch (e) {
                    power.history = [];
                }
            }
        }
    }

    // Other devices' batteries (mouse, keyboard, headset, ...).
    readonly property var otherDevices: UPower.devices.values.filter(d =>
        d.isPresent !== false && !d.isLaptopBattery && d.type !== UPowerDeviceType.LinePower
        && d.type !== UPowerDeviceType.Battery && d.percentage > 0)
    function devicePercent(d) { return Math.round(d.percentage > 1 ? d.percentage : d.percentage * 100); }
    function deviceName(d) { return d.model || UPowerDeviceType.toString(d.type); }
    function deviceIcon(d) {
        switch (d.type) {
        case UPowerDeviceType.Mouse: return "󰍽";
        case UPowerDeviceType.Keyboard: return "󰌌";
        case UPowerDeviceType.Headset: case UPowerDeviceType.Headphones: return "󰋋";
        case UPowerDeviceType.GamingInput: return "󰊗";
        case UPowerDeviceType.Phone: return "󰏲";
        case UPowerDeviceType.Tablet: return "󰓶";
        case UPowerDeviceType.Pen: return "󰏪";
        default: return "󰂄";
        }
    }

    // ---- Power profiles ----

    readonly property int profile: PowerProfiles.profile
    function setProfile(p) { PowerProfiles.profile = p; autoSwitched = false; }
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    readonly property string degradation: {
        switch (PowerProfiles.degradationReason) {
        case PerformanceDegradationReason.LapDetected: return "Performance is limited: laptop on a lap";
        case PerformanceDegradationReason.HighTemperature: return "Performance is limited: running hot";
        default: return "";
        }
    }
    function profileName(p) {
        return p === PowerProfile.PowerSaver ? "Power saver" : p === PowerProfile.Performance ? "Performance" : "Balanced";
    }

    // ---- Automatic profile ----
    //
    // A profile for each power source (settings.profileBattery,
    // settings.profileAc: "keep" = don't change, "saver", "balanced",
    // "performance"), applied at login, when plugged in or unplugged, and
    // when the setting for the current source changes. Below
    // settings.saverPercent on battery (if settings.saverBelow), power saver
    // wins. A profile picked by hand holds until the next plug/unplug.
    // Laptops only: without a battery nothing changes by itself.

    readonly property var autoOptions: [
        { value: "keep", text: "Don't change" },
        { value: "saver", text: "Saver" },
        { value: "balanced", text: "Balanced" },
        { value: "performance", text: "Performance" },
    ].filter(o => o.value !== "performance" || hasPerformance)
    // What the setting for the current source asks for (-1: nothing).
    function autoProfile() {
        if (!hasBattery) return -1;
        if (unplugged && settings.saverBelow && percent <= settings.saverPercent) return PowerProfile.PowerSaver;
        switch (unplugged ? settings.profileBattery : settings.profileAc) {
        case "saver": return PowerProfile.PowerSaver;
        case "balanced": return PowerProfile.Balanced;
        case "performance": return hasPerformance ? PowerProfile.Performance : PowerProfile.Balanced;
        default: return -1;
        }
    }
    property bool autoSwitched: false        // the current profile was set by this
    function checkAuto() {
        if (!ready) return;
        const p = autoProfile();
        if (p < 0) return;
        if (profile !== p) PowerProfiles.profile = p;
        autoSwitched = true;
    }
    // Crossing below the "low" percentage on battery: saver, once.
    property bool wasLow: false
    function checkLowSaver() {
        const low = hasBattery && unplugged && settings.saverBelow && percent <= settings.saverPercent;
        if (low && !wasLow) checkAuto();
        wasLow = low;
    }
    onUnpluggedChanged: {
        checkAuto();
        wasLow = false;
        checkLowSaver();
        checkLow();
        if (!unplugged) criticalTimer.stop();    // plugged in: no critical action
    }
    onPercentChanged: { checkLowSaver(); checkLow(); checkFullOnce(); }

    // ---- Low battery notifications (20%, 10%) ----

    property int warned: 100      // the lowest level we've warned about
    function checkLow() {
        if (!hasBattery || !ready) return;
        if (!unplugged) { warned = 100; return; }
        if (percent <= 5 && warned > 5) {
            warned = 5;
            criticalAct();
        } else if (percent <= 10 && warned > 10) {
            warned = 10;
            notify("Battery critical: " + Math.round(percent) + "%", "Plug in now.", "critical");
        } else if (percent <= 20 && warned > 20) {
            warned = 20;
            Status.show("󰂃", "Battery low: " + Math.round(percent) + "%", true);
        }
    }
    // ---- At 5%: the chosen action (default hibernate) ----
    readonly property var criticalOptions: [
        { value: "nothing", text: "Only warn", icon: "󰂃" },
        { value: "suspend", text: "Suspend", icon: "󰒲" },
        { value: "hibernate", text: "Hibernate", icon: "󰋊", hibernate: true },
        { value: "poweroff", text: "Shut down", icon: "󰐥" },
    ].filter(o => !o.hibernate || canHibernate)
    // Hibernate on a machine that can't: suspend instead.
    readonly property string criticalAction: settings.criticalAction === "hibernate" && !canHibernate
        ? "suspend" : settings.criticalAction
    function criticalAct() {
        const a = criticalAction;
        const what = { suspend: "Suspending", hibernate: "Hibernating", poweroff: "Shutting down" }[a];
        notify("Battery at " + Math.round(percent) + "%", what ? what + " in 30 seconds. Plug in to stop it." : "Plug in now.", "critical");
        if (what) criticalTimer.restart();
    }
    // 30 s to plug in; plugging in cancels (onUnpluggedChanged).
    Timer {
        id: criticalTimer
        interval: 30000
        onTriggered: if (power.unplugged) {
            if (power.criticalAction === "suspend") power.suspend();
            else if (power.criticalAction === "hibernate") power.hibernate();
            else if (power.criticalAction === "poweroff") power.poweroff();
        }
    }

    // Critical battery is a real notification (it stays until dismissed);
    // the rest are short messages from the clock (status/Status.qml).
    function notify(summary, body, urgency) {
        Quickshell.execDetached(["notify-send", "-a", "Power", "-u", urgency, "-i", "battery-caution", summary, body]);
    }

    // Not for the first moments after login, while values settle.
    property bool ready: false
    Timer { interval: 5000; running: true; onTriggered: { power.ready = true; power.checkAuto(); power.checkLowSaver(); power.checkLow(); power.applyLimit(); } }

    // ---- Charge limit ----
    //
    // The battery stops charging at `limit` %. The chosen limit is saved in
    // /var/lib/battery-charge-limit/limit, which the boot service applies
    // (modules/system/laptop.nix). "Charge to 100% once" sets 100 without
    // saving and goes back to the limit when full or unplugged.

    property int limit: -1                       // current value in /sys, -1 = not supported
    readonly property bool limitSupported: limit > 0
    readonly property int savedLimit: settings.limit > 0 ? settings.limit : limit
    readonly property bool fullOnce: settings.fullOnce
    readonly property string limitFile: sysBattery + "/charge_control_end_threshold"

    function readLimit() { limitReader.running = true; }
    Process {
        id: limitReader
        command: ["cat", power.limitFile]
        stdout: StdioCollector { onStreamFinished: power.limit = parseInt(text) || -1 }
        onExited: code => { if (code !== 0) power.limit = -1; }
    }
    function writeLimit(value, save) {
        const cmd = `echo ${value} > ${limitFile}` + (save ? ` && echo ${value} > /var/lib/battery-charge-limit/limit` : "");
        limitWriter.command = ["sh", "-c", cmd];
        limitWriter.running = true;
    }
    Process {
        id: limitWriter
        onExited: code => {
            if (code !== 0) Status.show("󰂃", "Couldn't change the charge limit (no permission)", true);
            power.readLimit();
        }
    }
    function setLimit(value) {
        settings.limit = value;
        settings.fullOnce = false;
        writeLimit(value, true);
    }
    function setFullOnce(on) {
        settings.fullOnce = on;
        writeLimit(on ? 100 : savedLimit, false);
    }
    // After a restart of Quickshell or the machine: put the right value back.
    function applyLimit() {
        if (!hasBattery) return;
        if (fullOnce) writeLimit(100, false);
        else readLimit();
    }
    function checkFullOnce() {
        if (fullOnce && ready && (full || percent >= 99.5)) setFullOnce(false);
    }
    onFullChanged: checkFullOnce()
    // Unplugged during "once": that charge is over.
    Connections {
        target: UPower
        function onOnBatteryChanged() { if (UPower.onBattery && power.fullOnce) power.setFullOnce(false); }
    }

    // ---- Screen and keyboard brightness (brightnessctl) ----

    property real brightness: -1       // 0..1, -1 = no backlight (desktop)
    property int kbdLevel: -1          // keyboard backlight step, -1 = none
    property int kbdMax: 0

    signal osd(string kind)            // shows the OSD (osd/Osd.qml)

    function setBrightness(change, showOsd) {
        brightnessProc.showOsd = showOsd;
        brightnessProc.command = ["brightnessctl", "-m", "-c", "backlight", "set", change];
        brightnessProc.running = true;
    }
    function refreshBrightness() {
        brightnessProc.showOsd = false;
        brightnessProc.command = ["brightnessctl", "-m", "-c", "backlight"];
        brightnessProc.running = true;
        kbdProc.command = ["brightnessctl", "-m", "-d", "*kbd_backlight"];
        kbdProc.running = true;
    }
    function setKbd(level) {
        kbdProc.command = ["brightnessctl", "-m", "-d", "*kbd_backlight", "set", String(level)];
        kbdProc.running = true;
    }
    Process {
        id: brightnessProc
        property bool showOsd: false
        stdout: StdioCollector {
            // -m: machine-readable, e.g. "intel_backlight,backlight,512,40%,1280"
            onStreamFinished: {
                const m = text.trim().split(",");
                if (m.length >= 5) {
                    power.brightness = parseInt(m[2]) / parseInt(m[4]);
                    if (brightnessProc.showOsd) power.osd("brightness");
                } else {
                    power.brightness = -1;
                }
            }
        }
    }
    Process {
        id: kbdProc
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().split(",");
                if (m.length >= 5) { power.kbdLevel = parseInt(m[2]); power.kbdMax = parseInt(m[4]); }
                else power.kbdLevel = -1;
            }
        }
    }
    Component.onCompleted: {
        refreshBrightness();
        Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/quickshell"]);
    }

    // The brightness keys call these (hypr/bindings/media.lua).
    IpcHandler {
        target: "brightness"
        function up(): void { power.setBrightness("5%+", true); }
        function down(): void { power.setBrightness("5%-", true); }
    }

    // ---- Keep awake and idle actions ----
    //
    // Idle times in seconds, 0 = never; separate on battery and plugged in.
    // Lock starts hyprlock (see lock()). Three things pause all of this:
    // - keep awake, the switch in the display popup (saved in power.json,
    //   so it stays on across logins until switched off);
    // - apps that ask to stay awake: over Wayland (respectInhibitors), or
    //   over D-Bus (a browser playing a video, Steam running a game),
    //   which screensaver-bridge (home/screensaver-bridge.py) turns into
    //   logind "idle" inhibitors, watched below (awakeApps); also
    //   `systemd-inhibit --what=idle <command>` from a terminal;
    // - a fullscreen window (Hyprland's idle_inhibit rule, hypr/windows.lua).

    property alias keepAwake: store.keepAwake
    // [{ who, why }] for each logind idle inhibitor; the display icon's tooltip
    // lists them.
    property var awakeApps: []
    readonly property bool stayAwake: keepAwake || awakeApps.length > 0
    function readInhibitors() { inhibitorList.running = true; }
    Process {
        id: inhibitorList
        command: ["busctl", "--system", "--json=short", "call", "org.freedesktop.login1",
            "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "ListInhibitors"]
        // each: [what ("idle:sleep:..."), who, why, mode, uid, pid]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    power.awakeApps = JSON.parse(text).data[0]
                        .filter(i => i[0].split(":").includes("idle") && i[3] === "block")
                        .map(i => ({ who: i[1], why: i[2] }));
                } catch (e) { power.awakeApps = []; }
            }
        }
    }
    // logind announces each change of its inhibitors (BlockInhibited);
    // read the list again then.
    Process {
        id: inhibitorWatch
        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser { onRead: line => { if (line.includes("BlockInhibited")) power.readInhibitors(); } }
        onStarted: power.readInhibitors()
        onExited: inhibitorRestart.start()
    }
    Timer { id: inhibitorRestart; interval: 5000; onTriggered: inhibitorWatch.running = true }
    // The idle monitors are switched on a moment after start: switched on
    // while they are still being created, they stay off; and they keep
    // their first timeout. So (Quickshell 0.3.2) a new time switches them
    // off and on again.
    property bool idleStarted: false
    Timer { id: idleStart; interval: 1000; running: true; onTriggered: power.idleStarted = true }
    function restartIdle() { idleStarted = false; idleStart.restart(); }
    readonly property var idleChoices: [0, 60, 120, 180, 300, 600, 900, 1200, 1800, 3600]
    function idleText(s) { return s <= 0 ? "Never" : s < 3600 ? (s / 60) + " min" : (s / 3600) + " h"; }
    function idle(kind, battery) { return settings[kind + (battery ? "Battery" : "Ac")]; }
    function setIdle(kind, battery, s) { settings[kind + (battery ? "Battery" : "Ac")] = s; }
    // For the dropdowns (ui/Choice.qml): the choices, and one slot per
    // column: [on battery, plugged in], or just [plugged in] on a desktop.
    readonly property var idleOptions: idleChoices.map(s => ({ value: s, text: idleText(s) }))
    function idleSlots(kind) {
        return hasBattery ? [idle(kind, true), idle(kind, false)] : [idle(kind, false)];
    }
    function setIdleSlot(kind, slot, s) { setIdle(kind, hasBattery && slot === 0, s); }
    function current(kind) { return idle(kind, hasBattery && unplugged); }

    IdleMonitor {
        id: dimIdle
        enabled: power.idleStarted && !power.stayAwake && power.current("dim") > 0 && power.brightness >= 0
        timeout: Math.max(1, power.current("dim"))
        respectInhibitors: true
        onTimeoutChanged: power.restartIdle()
        // brightnessctl -s saves the level, -r restores it.
        onIsIdleChanged: Quickshell.execDetached(isIdle
            ? ["brightnessctl", "-q", "-s", "-c", "backlight", "set", "10%"]
            : ["brightnessctl", "-q", "-r", "-c", "backlight"])
    }
    IdleMonitor {
        id: lockIdle
        enabled: power.idleStarted && !power.stayAwake && power.current("lock") > 0
        timeout: Math.max(1, power.current("lock"))
        respectInhibitors: true
        onTimeoutChanged: power.restartIdle()
        // --grace 5: for 5 seconds after an idle lock, moving the mouse or
        // a key unlocks without a password (in case you were just reading).
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["sh", "-c", "pidof hyprlock || hyprlock --grace 5"])
    }
    IdleMonitor {
        id: offIdle
        enabled: power.idleStarted && !power.stayAwake && power.current("screenOff") > 0
        timeout: Math.max(1, power.current("screenOff"))
        respectInhibitors: true
        onTimeoutChanged: power.restartIdle()
        // Hyprland's Lua config: dispatch takes a Lua dispatcher.
        onIsIdleChanged: Hyprland.dispatch(`hl.dsp.dpms({ action = "${isIdle ? "off" : "on"}" })`)
    }
    IdleMonitor {
        id: suspendIdle
        enabled: power.idleStarted && !power.stayAwake && power.current("suspend") > 0
        timeout: Math.max(1, power.current("suspend"))
        respectInhibitors: true
        onTimeoutChanged: power.restartIdle()
        onIsIdleChanged: if (isIdle) power.suspend()
    }

    // ---- Session ----

    property bool canHibernate: false
    Process {
        // Hibernate needs a swap partition to resume from (set up in
        // modules/system/hardware.nix) and logind's yes.
        running: true
        command: ["sh", "-c", "[ \"$(cat /sys/power/resume)\" != 0:0 ] && busctl --system call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate"]
        stdout: StdioCollector { onStreamFinished: power.canHibernate = /"(yes|challenge)"/.test(text) }
    }
    // The lock screen is hyprlock (hypr/hyprlock.conf). loginctl asks the
    // system to lock, and hypridle (hypr/hypridle.conf) starts hyprlock.
    function lock() { Quickshell.execDetached(["loginctl", "lock-session"]); }
    function suspend() { Quickshell.execDetached(["systemctl", "suspend"]); }
    function hibernate() { Quickshell.execDetached(["systemctl", "hibernate"]); }
    function logout() { Hyprland.dispatch("hl.dsp.exit()"); }
    function reboot() { Quickshell.execDetached(["systemctl", "reboot"]); }
    function poweroff() { Quickshell.execDetached(["systemctl", "poweroff"]); }

    // ---- Popup ----

    property int viewers: 0
    onViewersChanged: if (viewers > 0) {
        if (hasBattery) { details.running = true; historyProc.running = true; readLimit(); }
        refreshBrightness();
    }

    // ---- Settings ----

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/quickshell/power.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        printErrors: false
        JsonAdapter {
            id: store
            property int limit: -1               // chosen charge limit, -1 = not chosen yet
            property bool fullOnce: false
            property string profileBattery: "balanced"
            property string profileAc: "performance"
            property bool saverBelow: true
            property int saverPercent: 20
            onProfileBatteryChanged: if (power.unplugged) power.checkAuto()
            onProfileAcChanged: if (!power.unplugged) power.checkAuto()
            onSaverBelowChanged: { power.wasLow = false; power.checkLowSaver(); }
            onSaverPercentChanged: { power.wasLow = false; power.checkLowSaver(); }
            property int dimBattery: 120
            property int lockBattery: 300
            property int screenOffBattery: 300
            property int suspendBattery: 900
            property int dimAc: 300
            property int lockAc: 600
            property int screenOffAc: 600
            property int suspendAc: 0
            property string criticalAction: "hibernate"   // at 5%: nothing, suspend, hibernate, poweroff
            property bool keepAwake: false        // the display popup's switch
        }
    }
    readonly property QtObject settings: store
}
