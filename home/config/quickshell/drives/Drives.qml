// Removable drives (USB sticks and disks, SD cards): what's plugged in,
// mounting, opening and ejecting. Nothing mounts by itself: the bar's drive
// icon (bar/DriveIcon.qml, shown only while a drive is plugged in) or
// Super+Ctrl+D / "Drives" in the launcher open the list; Mount mounts and
// opens the drive's files.
//
// udisks (a system service, modules/desktop/default.nix) does the mounting
// without root: polkit lets the user at the screen mount removable drives.
// They appear under /run/media/<user>/<label>.
//   list:   lsblk (re-read when udev says a block device came or went)
//   mount:  udisksctl mount -b /dev/sdb1
//   eject:  udisksctl unmount for each mounted part, then power-off

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.status

Singleton {
    id: drives

    // [{ path, name, size, transport, volumes: [{ path, label, fstype, size,
    //    mountpoint, avail }] }]
    property var list: []
    readonly property bool anyMounted: list.some(d => d.volumes.some(v => v.mountpoint))
    // path -> "mount" | "unmount" | "eject" while running; path -> text after a failure
    property var busy: ({})
    property int viewers: 0         // the popup is open
    property var errors: ({})
    function setIn(prop, key, value) {
        const copy = Object.assign({}, drives[prop]);
        if (value) copy[key] = value; else delete copy[key];
        drives[prop] = copy;
    }

    // ---- Reading ----

    Process {
        id: lsblk
        command: ["lsblk", "-J", "-b", "-o", "PATH,PKNAME,TYPE,RM,HOTPLUG,TRAN,VENDOR,MODEL,LABEL,FSTYPE,SIZE,MOUNTPOINT,FSAVAIL"]
        stdout: StdioCollector { onStreamFinished: drives.parse(text) }
    }
    function refresh() { if (!lsblk.running) lsblk.running = true; else again.restart(); }
    Timer { id: again; interval: 300; onTriggered: drives.refresh() }

    function parse(text) {
        let all = [];
        try { all = JSON.parse(text).blockdevices ?? []; } catch (e) { return; }
        const system = ["/", "/boot", "/nix", "/home"];
        const result = [];
        for (const d of all) {
            if (d.type !== "disk") continue;
            const removable = d.rm || d.hotplug || d.tran === "usb" || d.tran === "mmc";
            if (!removable || d.size === 0) continue;    // an empty card reader
            const name = d.path.replace("/dev/", "");
            const parts = all.filter(p => p.pkname === name && p.type === "part");
            // A stick formatted without partitions has its filesystem on
            // the disk itself.
            const vols = (parts.length ? parts : [d]).filter(p => p.fstype && p.fstype !== "swap");
            if (vols.some(v => system.includes(v.mountpoint))) continue;  // booted from it
            result.push({
                path: d.path,
                name: drives.driveName(d.vendor, d.model),
                size: d.size,
                transport: d.tran === "mmc" || name.startsWith("mmcblk") ? "sd" : "usb",
                volumes: vols.map(v => ({
                    path: v.path,
                    label: v.label || "",
                    fstype: v.fstype,
                    size: v.size,
                    mountpoint: v.mountpoint || "",
                    avail: v.fsavail ?? -1,
                    // Encrypted drives: not handled yet (NOTES.md).
                    locked: v.fstype === "crypto_LUKS",
                })),
            });
        }
        list = result;
    }

    // udev tells when a block device comes, goes or changes (mount and
    // unmount count too): read the list again, once things settle.
    Process {
        running: true
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=block"]
        stdout: SplitParser { onRead: settle.restart() }
    }
    Timer { id: settle; interval: 400; onTriggered: drives.refresh() }
    Component.onCompleted: refresh()

    // "SanDisk Ultra"; the vendor left out when the model already says it.
    function driveName(vendor, model) {
        vendor = (vendor ?? "").trim(); model = (model ?? "").trim();
        if (vendor && model.toLowerCase().startsWith(vendor.toLowerCase())) vendor = "";
        return [vendor, model].filter(x => x).join(" ") || "Drive";
    }

    // ---- Actions ----

    function volumeName(v) { return v.label || sizeText(v.size) + " volume"; }

    function mount(v, open) {
        setIn("busy", v.path, "mount");
        setIn("errors", v.path, "");
        run(["udisksctl", "mount", "--no-user-interaction", "-b", v.path], (ok, out) => {
            setIn("busy", v.path, "");
            if (!ok) { fail(v.path, "Couldn't mount", out); return; }
            // "Mounted /dev/sdb1 at /run/media/<user>/STICK"
            const m = out.match(/ at (.+?)\.?\s*$/m);
            if (open && m) openFolder(m[1]);
        });
    }
    function unmount(v, then) {
        setIn("busy", v.path, "unmount");
        setIn("errors", v.path, "");
        run(["udisksctl", "unmount", "--no-user-interaction", "-b", v.path], (ok, out) => {
            setIn("busy", v.path, "");
            if (!ok) fail(v.path, "Couldn't unmount", out);
            if (then) then(ok);
        });
    }
    // Unmount everything on the drive, then power it off: safe to pull out.
    function eject(d) {
        const mounted = d.volumes.filter(v => v.mountpoint);
        setIn("busy", d.path, "eject");
        setIn("errors", d.path, "");
        const next = i => {
            if (i < mounted.length) { unmount(mounted[i], ok => ok ? next(i + 1) : setIn("busy", d.path, "")); return; }
            run(["udisksctl", "power-off", "--no-user-interaction", "-b", d.path], ok => {
                setIn("busy", d.path, "");
                // Some readers can't be powered off; unmounted is safe too.
                Status.show("󰕓", d.name + ": safe to remove");
            });
        };
        next(0);
    }
    signal opened()
    function openFolder(dir) { Quickshell.execDetached(["xdg-open", dir]); opened(); }

    function fail(path, what, out) {
        const busyText = /target is busy|device is busy/i.test(out);
        const authText = /not authorized/i.test(out);
        const text = busyText ? "In use: close the files and windows using it"
            : authText ? "Not allowed (no permission)"
            : (out.split("\n").find(l => l.trim()) ?? "failed").replace(/^Error[^:]*:\s*/, "").slice(0, 120);
        setIn("errors", path, text);
        // The popup shows it already when it's open.
        if (viewers === 0) Status.show("󰕓", what + ": " + text, true);
    }

    // Runs a command; then(ok, output) when it ends.
    Component {
        id: runner
        Process {
            property var then
            stdout: StdioCollector { id: o }
            stderr: StdioCollector { id: e }
            onExited: code => { then(code === 0, o.text + e.text); destroy(); }
        }
    }
    function run(cmd, then) {
        const p = runner.createObject(drives, { command: cmd, then: then });
        p.running = true;
    }

    function sizeText(b) {
        if (b < 0) return "";
        const units = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (b >= 1000 && i < units.length - 1) { b /= 1000; i++; }
        return (b >= 10 || i === 0 ? Math.round(b) : b.toFixed(1)) + " " + units[i];
    }

    // ---- Commands (Super+Ctrl+D, the launcher's "Drives") ----
    signal panelWanted()
    IpcHandler {
        target: "drives"
        function toggle(): void { drives.panelWanted(); }
    }
}
