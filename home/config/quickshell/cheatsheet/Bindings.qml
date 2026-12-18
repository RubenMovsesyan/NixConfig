// The key bindings cheat sheet's list: Hyprland's bindings that have a
// description (`hyprctl binds -j`), read every time the sheet opens, so it
// always matches the config. Descriptions are "Section: what it does"; see
// home/config/hypr/bindings/bind.lua (my.bind). Running an entry asks
// Hyprland to do what its keys do: `hyprctl eval "my.run('SUPER + Q')"`.
//   qs ipc call cheatsheet toggle      (Super+K)

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: bindings

    property bool open: false
    property var entries: []   // { section, text, keys, canon, runnable }

    // The order sections appear in; any other section comes after these.
    readonly property var sections: ["Windows", "Workspaces", "Apps", "Capture", "Clipboard",
                                     "Notifications", "System", "Media", "Mouse"]

    function toggle() {
        if (open) { open = false; return; }
        loader.running = true;      // opens when the list has been read
    }

    Process {
        id: loader
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { bindings.entries = bindings.parse(text); bindings.open = true; }
        }
    }

    // Modifier bits in Hyprland's modmask, in the order they're written.
    readonly property var mods: [[64, "SUPER", "Super"], [1, "SHIFT", "Shift"],
                                 [4, "CTRL", "Ctrl"], [8, "ALT", "Alt"]]
    readonly property var keyNames: ({
        RETURN: "Enter", SPACE: "Space", TAB: "Tab", ESCAPE: "Esc", COMMA: ",",
        EQUAL: "=", MINUS: "-", DOWN: "↓", UP: "↑", LEFT: "←", RIGHT: "→",
        "MOUSE:272": "Drag", "MOUSE:273": "Right-drag",
        MOUSE_DOWN: "Wheel ↓", MOUSE_UP: "Wheel ↑",
        XF86AUDIORAISEVOLUME: "Volume +", XF86AUDIOLOWERVOLUME: "Volume −",
        XF86AUDIOMUTE: "Mute", XF86AUDIOMICMUTE: "Mic mute",
        XF86MONBRIGHTNESSUP: "Brightness +", XF86MONBRIGHTNESSDOWN: "Brightness −",
        XF86AUDIOPLAY: "Play", XF86AUDIOPAUSE: "Pause",
        XF86AUDIONEXT: "Next", XF86AUDIOPREV: "Previous"
    })

    function parse(json) {
        let rows = [];
        for (const b of JSON.parse(json)) {
            if (!b.has_description || b.submap !== "") continue;
            const at = b.description.indexOf(": ");
            const key = b.key.toUpperCase();
            const on = bindings.mods.filter(m => b.modmask & m[0]);
            rows.push({
                section: at > 0 ? b.description.slice(0, at) : "Other",
                text: at > 0 ? b.description.slice(at + 2) : b.description,
                mods: on.map(m => m[2]),
                key: bindings.keyNames[key] ?? (key.length === 1 ? key : b.key),
                canon: on.map(m => m[1]).concat([key]).join(" + "),
                runnable: !b.mouse
            });
        }
        rows = collapse(rows);
        const rank = s => { const i = bindings.sections.indexOf(s); return i < 0 ? 99 : i; };
        // Sort by section only; within one, keep the config's order.
        return rows.map((r, i) => [r, i])
                   .sort((a, b) => rank(a[0].section) - rank(b[0].section) || a[1] - b[1])
                   .map(p => p[0]);
    }

    // Numbered runs ("Go to 1" … "Go to 10" on Super+1 … Super+0) become
    // one row, "Go to 1–10" on Super + 1…0. They can't be run from here.
    function collapse(rows) {
        let out = [], runs = {};
        for (const r of rows) {
            const m = r.text.match(/^(.*) (\d+)$/);
            if (!m || !/^\d$/.test(r.key)) { out.push(r); continue; }
            const id = r.section + "|" + m[1] + "|" + r.mods.join("+");
            if (!runs[id]) {
                runs[id] = { section: r.section, base: m[1], mods: r.mods, items: [] };
                out.push(runs[id]);
            }
            runs[id].items.push({ n: +m[2], row: r });
        }
        return [].concat(...out.map(r => {
            if (!r.items) return r;
            if (r.items.length < 3) return r.items.map(i => i.row);
            const ns = r.items.map(i => i.n);
            return {
                section: r.section, mods: r.mods, runnable: false, canon: "",
                text: r.base + " " + Math.min(...ns) + "–" + Math.max(...ns),
                key: r.items[0].row.key + "…" + r.items[r.items.length - 1].row.key
            };
        }));
    }

    function run(entry) {
        if (!entry.runnable) return;
        open = false;
        // Wait for the sheet to close, so the action reaches the window
        // that was focused before (copy / paste, close, ...).
        runTimer.canon = entry.canon;
        runTimer.restart();
    }
    Timer {
        id: runTimer
        property string canon
        interval: 200
        onTriggered: Quickshell.execDetached(["hyprctl", "eval", "my.run('" + canon + "')"])
    }

    IpcHandler {
        target: "cheatsheet"
        function toggle(): void { bindings.toggle(); }
    }
}
