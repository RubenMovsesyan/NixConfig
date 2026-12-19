pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Monitor settings: what the Displays popup (DisplaySettings.qml) shows
// and changes. Per monitor: on/off, resolution + refresh rate, scale,
// orientation, position (dragged on the popup's map), mirroring, variable
// refresh rate, 10-bit colour.
//
// Trying and keeping are separate:
//   apply()   sends the new rules to Hyprland live (`hyprctl eval`), without
//             saving, and starts a 15 s countdown;
//   keep()    saves them to ~/.local/state/hypr/monitors.lua (where Nix
//             never writes; home/config/hypr/hyprland.lua reads it at start
//             and on every reload);
//   revert()  (or the countdown running out) reloads Hyprland's config,
//             which brings back the saved file. If anything dies halfway,
//             a reload or restart also goes back to the last kept settings.
// Saved rules match monitors by description ("desc:BOE 0x07C9"), so a
// monitor keeps its settings on another port.

Singleton {
    id: monitors

    // The popup: open on the screen in use (`qs ipc call display settings`).
    property bool open: false

    // ---- What Hyprland has now ----
    // `hyprctl monitors all -j`: also the monitors that are off (Hyprland's
    // own monitor list leaves those out).
    property var current: []
    function refresh() { query.running = true; }
    Process {
        id: query
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { monitors.current = JSON.parse(text); } catch (e) { monitors.current = []; }
                if (!monitors.pending) monitors.reset();
            }
        }
    }
    onOpenChanged: if (open) refresh()
    // A monitor plugged in or out while the popup is open.
    readonly property int count: Hyprland.monitors.values.length
    onCountChanged: if (open && !pending) refresh()

    // ---- The draft: what the popup edits ----
    // One entry per monitor:
    //   { name, desc, enabled, width, height, refresh, scale, transform,
    //     x, y, mirror ("" = none), vrr (0 off, 1 on, 2 fullscreen only),
    //     bitdepth (8 or 10), modes: [{ width, height, refresh }] }
    property var draft: []
    property bool changed: false        // the draft differs from `current`
    property string selected: ""        // the monitor the controls show

    function parseModes(list) {
        // "1920x1080@60.00Hz" -> { width, height, refresh }
        return (list || []).map(s => {
            const m = /^(\d+)x(\d+)@([\d.]+)/.exec(s);
            return m ? { width: +m[1], height: +m[2], refresh: +m[3] } : null;
        }).filter(m => m);
    }
    function fromHyprland(m) {
        return {
            name: m.name,
            desc: m.description || "",
            enabled: !m.disabled,
            width: m.width, height: m.height,
            refresh: Math.round(m.refreshRate * 100) / 100,
            scale: m.scale,
            transform: m.transform % 4,     // 4-7 are the flipped ones: not offered
            x: m.x, y: m.y,
            // Hyprland gives the mirrored monitor's id; rules take its name.
            mirror: current.find(c => m.mirrorOf !== "none" && String(c.id) === String(m.mirrorOf))?.name ?? "",
            // Hyprland only says on/off: "fullscreen only" (2) comes from the
            // saved file.
            vrr: savedVrr(m.description) === 2 ? 2 : m.vrr ? 1 : 0,
            bitdepth: /2101010/.test(m.currentFormat || "") ? 10 : 8,
            modes: parseModes(m.availableModes),
        };
    }
    // The vrr value saved for a monitor (-1: none saved).
    function savedVrr(desc) {
        const text = saved.text() || "";
        for (const line of text.split("\n")) {
            if (line.indexOf(JSON.stringify("desc:" + desc)) < 0) continue;
            const v = /vrr = (\d)/.exec(line);
            if (v) return +v[1];
        }
        return -1;
    }
    function reset() {
        draft = current.map(fromHyprland);
        changed = false;
        if (!draft.find(m => m.name === selected)) selected = draft.length ? draft[0].name : "";
    }
    function get(name) { return draft.find(m => m.name === name); }

    // Change fields of one monitor: set("eDP-1", { scale: 1.25 }).
    function set(name, fields) {
        const before = get(name);
        draft = draft.map(m => m.name === name ? Object.assign({}, m, fields) : m);
        // Coming back into the layout (turned on, or no longer mirroring):
        // its old position means nothing (a mirror sits on the other
        // screen), so start it at the right of the others, top-aligned.
        const after = get(name);
        const wasPlaced = before && before.enabled && !before.mirror;
        if (!wasPlaced && after.enabled && !after.mirror) {
            const others = placed().filter(m => m.name !== name);
            const right = others.length ? Math.max(...others.map(m => m.x + logical(m).w)) : 0;
            const top = others.length ? Math.min(...others.map(m => m.y)) : 0;
            draft = draft.map(m => m.name === name ? Object.assign({}, m, { x: right, y: top }) : m);
        }
        changed = true;
        if ("scale" in fields || "transform" in fields || "width" in fields || "enabled" in fields || "mirror" in fields)
            arrange(name);
    }

    // Size on the desktop (what positions are measured in): the mode divided
    // by the scale, width and height swapped when turned by 90 or 270°.
    function logical(m) {
        const w = Math.round(m.width / m.scale), h = Math.round(m.height / m.scale);
        return m.transform % 2 ? { w: h, h: w } : { w, h };
    }
    // Monitors that take part in the layout: on, and not mirroring another.
    function placed() { return draft.filter(m => m.enabled && !m.mirror); }

    // ---- Choices for the controls ----

    // Resolutions, biggest first; refresh rates for one resolution.
    function resolutions(m) {
        const seen = {};
        return m.modes.filter(o => {
            const k = o.width + "x" + o.height;
            if (seen[k]) return false;
            seen[k] = true;
            return true;
        }).sort((a, b) => b.width * b.height - a.width * a.height);
    }
    function refreshRates(m) {
        return m.modes.filter(o => o.width === m.width && o.height === m.height)
            .map(o => o.refresh).sort((a, b) => b - a);
    }
    // Scales Hyprland accepts for a mode: it wants whole logical pixels, and
    // scales in 1/120 steps (Wayland's fractional scaling), else it snaps
    // to a "nearby" one by itself. So: k/120 where width and height both
    // divide cleanly, from 1 to 3.
    function scales(m) {
        const out = [];
        for (let k = 120; k <= 360; k++) {
            if ((m.width * 120) % k === 0 && (m.height * 120) % k === 0) out.push(k / 120);
        }
        if (!out.some(s => Math.abs(s - m.scale) < 0.001)) out.push(m.scale);   // keep what it has
        return out.sort((a, b) => a - b);
    }
    function scaleText(s) { return (Math.round(s * 1000) / 1000) + "×"; }
    readonly property var orientations: [
        { value: 0, text: "Normal" },
        { value: 1, text: "90°" },
        { value: 2, text: "180°" },
        { value: 3, text: "270°" },
    ]
    readonly property var vrrModes: [
        { value: 0, text: "Off" },
        { value: 1, text: "On" },
        { value: 2, text: "Fullscreen only" },
    ]

    // ---- Arranging ----

    // After a change of size (scale, mode, turning) or a monitor coming or
    // going, keep the layout together: a monitor that now overlaps another,
    // or no longer touches any, moves to the nearest free spot beside the
    // others (drop()). The changed monitor goes first, then the rest from
    // nearest to farthest, so a row of screens closes up in order.
    function box(m) { return Object.assign({ name: m.name, x: m.x, y: m.y }, logical(m)); }
    function touching(a, b) {
        const sideBySide = (a.x + a.w === b.x || b.x + b.w === a.x) && a.y < b.y + b.h && b.y < a.y + a.h;
        const stacked = (a.y + a.h === b.y || b.y + b.h === a.y) && a.x < b.x + b.w && b.x < a.x + a.w;
        return sideBySide || stacked;
    }
    function settle(name) {
        const me = get(name);
        if (!me || !me.enabled || me.mirror) return;
        const mine = box(me);
        const others = placed().filter(m => m.name !== name).map(box);
        if (!others.length) return;
        if (others.some(o => overlaps(mine, o)) || !others.some(o => touching(mine, o)))
            drop(name, me.x, me.y, 0.5);    // pushed, not placed by hand: line up
    }
    function arrange(changedName) {
        const c = get(changedName);
        settle(changedName);
        const from = c ? box(c) : { x: 0, y: 0 };
        placed().filter(m => m.name !== changedName)
            .sort((a, b) => Math.hypot(a.x - from.x, a.y - from.y) - Math.hypot(b.x - from.x, b.y - from.y))
            .forEach(m => settle(m.name));
        if (!placed().length) return;
        const pos = {};
        for (const m of placed()) pos[m.name] = { x: m.x, y: m.y };
        normalize(pos);
    }
    // Shift everything so the top-left monitor is at 0,0 (Hyprland's
    // convention) and write the positions into the draft.
    function normalize(pos) {
        const names = Object.keys(pos);
        if (!names.length) return;
        const minX = Math.min(...names.map(n => pos[n].x));
        const minY = Math.min(...names.map(n => pos[n].y));
        draft = draft.map(m => pos[m.name] ? Object.assign({}, m, { x: pos[m.name].x - minX, y: pos[m.name].y - minY }) : m);
    }
    function overlaps(a, b) {
        return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
    }
    // Where a dragged monitor lands: next to another one (left, right,
    // above, below), lined up by an edge or the centre when close; the
    // closest spot to where it was dropped that overlaps nothing. `snap`:
    // how strongly lining up wins, as a share of the screen's smaller side.
    function drop(name, x, y, snap) {
        if (snap === undefined) snap = 0.2;
        const me = get(name);
        if (!me) return;
        const size = logical(me);
        const others = placed().filter(m => m.name !== name).map(m => Object.assign({ name: m.name }, logical(m), { x: m.x, y: m.y }));
        if (!others.length) { normalize({ [name]: { x: 0, y: 0 } }); changed = true; return; }
        const spots = [];
        for (const o of others) {
            // Beside it: x fixed by the side, y lined up (top, centre, bottom) or kept.
            for (const sx of [o.x + o.w, o.x - size.w]) {
                for (const sy of [o.y, o.y + (o.h - size.h) / 2, o.y + o.h - size.h])
                    spots.push({ x: sx, y: Math.round(sy) });
                spots.push({ x: sx, y, free: true });
            }
            // Above or below it.
            for (const sy of [o.y + o.h, o.y - size.h]) {
                for (const sx of [o.x, o.x + (o.w - size.w) / 2, o.x + o.w - size.w])
                    spots.push({ x: Math.round(sx), y: sy });
                spots.push({ x, y: sy, free: true });
            }
        }
        let best = null, bestDist = Infinity;
        for (const s of spots) {
            const box = { x: s.x, y: s.y, w: size.w, h: size.h };
            if (others.some(o => overlaps(box, o))) continue;
            // Lining up (an edge or the centre) wins over the exact drop
            // point when it's that close.
            const d = Math.hypot(s.x - x, s.y - y) + (s.free ? Math.min(size.w, size.h) * snap : 0);
            if (d < bestDist) { best = s; bestDist = d; }
        }
        if (!best) return;
        const pos = { [name]: { x: best.x, y: best.y } };
        for (const o of others) pos[o.name] = { x: o.x, y: o.y };
        normalize(pos);
        changed = true;
    }

    // ---- Rules ----

    // One Hyprland monitor rule (Lua) for a monitor; `by` is what it's
    // matched on: the port name (trying live) or "desc:..." (saved).
    function rule(m, by) {
        const out = `output = ${JSON.stringify(by)}`;
        if (!m.enabled) return `hl.monitor({ ${out}, disabled = true })`;
        const parts = [
            out,
            `mode = "${m.width}x${m.height}@${m.refresh}"`,
            `position = "${m.x}x${m.y}"`,
            `scale = ${Math.round(m.scale * 1e6) / 1e6}`,
            `transform = ${m.transform}`,
            `vrr = ${m.vrr}`,
            `bitdepth = ${m.bitdepth}`,
        ];
        if (m.mirror) parts.push(`mirror = ${JSON.stringify(m.mirror)}`);
        return `hl.monitor({ ${parts.join(", ")} })`;
    }
    function matchBy(m) { return m.desc ? "desc:" + m.desc : m.name; }

    // ---- Apply, keep, revert ----

    property bool pending: false        // applied, waiting for Keep
    property int countdown: 0
    readonly property int keepSeconds: 15

    // Never every monitor off: that's a black desktop with no way back.
    readonly property bool valid: draft.some(m => m.enabled && !m.mirror)

    function apply() {
        if (!valid) return;
        const rules = draft.map(m => rule(m, m.name)).join("\n");
        Quickshell.execDetached(["hyprctl", "eval", rules]);
        pending = true;
        countdown = keepSeconds;
        tick.restart();
    }
    Timer {
        id: tick
        interval: 1000
        repeat: true
        onTriggered: {
            monitors.countdown -= 1;
            if (monitors.countdown <= 0) monitors.revert();
        }
    }
    function keep() {
        tick.stop();
        pending = false;
        changed = false;
        save();
        refreshLater.restart();
    }
    function revert() {
        tick.stop();
        pending = false;
        Quickshell.execDetached(["hyprctl", "reload"]);   // back to the saved file
        refreshLater.restart();
    }
    // Hyprland needs a moment to switch modes before its list is current.
    Timer { id: refreshLater; interval: 1500; onTriggered: monitors.refresh() }

    // ---- The saved file ----

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/hypr"
    function save() {
        const lines = [
            "-- This machine's monitor settings, written by the Displays popup",
            "-- (Quickshell: home/config/quickshell/display/Monitors.qml). Read by",
            "-- hyprland.lua after its \"best mode, auto scale\" fallback, so these",
            "-- win. Not managed by Nix; the popup rewrites this file on Keep.",
            "",
        ].concat(draft.map(m => rule(m, matchBy(m))));
        writer.command = ["sh", "-c", 'mkdir -p "$1" && printf %s "$2" > "$1/monitors.lua"',
            "sh", dir, lines.join("\n") + "\n"];
        writer.running = true;
    }
    Process { id: writer; onExited: saved.reload() }
    FileView {
        id: saved
        path: monitors.dir + "/monitors.lua"
        blockLoading: true
        printErrors: false
    }
}
