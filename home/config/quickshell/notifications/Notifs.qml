// Notifications: Quickshell is the desktop's notification service (it
// replaced mako). Apps send them over D-Bus (`notify-send` does too); this
// file receives them and decides what happens: a popup (Popups.qml), the
// history (the bell's panel, NotificationPanel.qml), a sound, or nothing.
//
// - history: newest first, saved to ~/.local/state/quickshell/
//   notification-history.json, kept 7 days (pinned ones until unpinned).
// - rules per app: show (popup), digest (one card that counts up), quiet
//   (history only), mute (dropped); "important" gets through do-not-disturb.
// - do-not-disturb: by hand, or automatically while something is
//   fullscreen, while the screen is shared, or on a schedule. Critical
//   notifications always get through.
// - settings (rules, do-not-disturb, sounds): ~/.local/state/quickshell/
//   notifications.json.
//
// Our own short messages (Wi-Fi connected, ...) don't come here: they slide
// out from the clock instead (status/Status.qml).

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Notifications

Singleton {
    id: notifs

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell"

    // ---- Receiving ----

    NotificationServer {
        id: server
        keepOnReload: false
        persistenceSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        onNotification: n => notifs.receive(n)
    }

    // History entries: plain objects, newest first (what's saved). A new
    // array is assigned on every change, so everything showing it updates.
    property var entries: []
    // The live notification behind an entry, while the app still has it
    // open (its buttons and reply work only then): key -> Notification.
    property var live: ({})
    property int liveRevision: 0
    property int keySeed: 0

    function receive(n) {
        const app = n.appName || "Unknown";
        const rule = ruleFor(app);
        if (rule.mode === "mute") return;     // not tracked: dropped
        // The same message again within a few seconds (a web app open in
        // several tabs): one is enough.
        const now = Date.now();
        if (entries.some(e => e.app === app && e.summary === n.summary && e.body === n.body && now - e.time < 3000))
            return;

        n.tracked = true;
        const key = "n" + now + "-" + (keySeed++);
        const e = snapshot(n, key);
        live[key] = n;
        liveRevision++;
        watcher.createObject(notifs, { target: n, key: key });
        entries = [e].concat(entries);
        limitLive();
        saveSoon();

        const critical = n.urgency === NotificationUrgency.Critical;
        if (rule.mode === "quiet") return;                       // history only
        if (dndActive && !rule.important && !critical) { missed++; return; }
        const silent = n.hints["suppress-sound"] === true;
        // The panel is open: it shows up in the list there (a popup would
        // land behind the panel).
        if (viewers > 0) { if (!silent) playSound(critical ? settings.soundCritical : settings.soundNormal); return; }
        if (rule.mode === "digest") showDigest(app, e, silent);
        else showPopup(e, silent);
    }

    // What a card shows and the history keeps, read from the notification.
    function snapshot(n, key) {
        let icon = String(n.appIcon || "");
        let image = String(n.image || "");
        // `notify-send -i name` arrives as the image "image://icon/name": an
        // icon to look up, not a picture.
        if (image.startsWith("image://icon/")) {
            if (!icon) icon = image.slice("image://icon/".length);
            image = "";
        }
        if (!icon) icon = String(n.desktopEntry || "");
        const plain = plainText(n.summary + " " + n.body);
        const value = Number(n.hints["value"]);
        return {
            key: key,
            app: n.appName || "Unknown",
            appIcon: icon,
            desktopEntry: String(n.desktopEntry || ""),
            summary: String(n.summary || ""),
            body: cleanBody(n.body || ""),
            // A picture sent as data only lives as long as the notification;
            // a file path can be kept.
            imagePath: /^(\/|file:\/\/)/.test(image) ? image : "",
            urgency: n.urgency === NotificationUrgency.Critical ? 2 : n.urgency === NotificationUrgency.Low ? 0 : 1,
            time: Date.now(),
            read: false,
            pinned: false,
            snoozedUntil: 0,
            transient: n.transient === true,
            progress: isFinite(value) && n.hints["value"] !== undefined ? Math.max(0, Math.min(100, value)) : -1,
            code: findCode(plain),
            link: findLink(n.body || ""),
            requested: n.expireTimeout > 0 ? n.expireTimeout * 1000 : 0,
        };
    }

    // The app updated a notification it sent (a download's progress, ...):
    // same entry, new text.
    Component {
        id: watcher
        Connections {
            property string key
            function onSummaryChanged() { notifs.refresh(key); }
            function onBodyChanged() { notifs.refresh(key); }
            function onHintsChanged() { notifs.refresh(key); }
            function onClosed(reason) { notifs.closedByApp(key, reason); destroy(); }
        }
    }
    function refresh(key) {
        const n = live[key];
        const i = entries.findIndex(e => e.key === key);
        if (!n || i < 0) return;
        const fresh = snapshot(n, key);
        const old = entries[i];
        fresh.time = old.time; fresh.read = old.read; fresh.pinned = old.pinned;
        const copy = entries.slice();
        copy[i] = fresh;
        entries = copy;
        saveSoon();
    }
    function closedByApp(key, reason) {
        delete live[key];
        liveRevision++;
        // The app took it back (read elsewhere, call answered): off the
        // screen, but kept in the history.
        if (reason === NotificationCloseReason.CloseRequested) removePopup(key);
        const e = find(key);
        if (e && e.transient) removeEntry(key, false);
    }
    // Live notifications are kept for their buttons; not too many.
    function limitLive() {
        const keys = Object.keys(live);
        if (keys.length <= 100) return;
        const oldest = entries.filter(e => live[e.key] && !e.pinned).slice(-(keys.length - 100));
        for (const e of oldest) live[e.key].expire();
    }

    function find(key) { return entries.find(e => e.key === key) ?? null; }
    function update(key, change) {
        entries = entries.map(e => e.key === key ? Object.assign({}, e, change) : e);
        saveSoon();
    }
    function removeEntry(key, dismissLive) {
        const n = live[key];
        if (n && dismissLive) n.dismiss();
        removePopup(key);
        entries = entries.filter(e => e.key !== key);
        saveSoon();
    }

    // ---- Text helpers ----

    function plainText(t) { return String(t).replace(/<[^>]*>/g, " ").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">"); }
    // Markup apps may use: b, i, u, a; no pictures (they could load
    // anything from anywhere).
    function cleanBody(t) { return String(t).replace(/<img[^>]*>/gi, "").replace(/\n/g, "<br>"); }
    // A verification code: a number near a word saying it's one, so an
    // order number or a year isn't offered.
    function findCode(t) {
        if (!/\b(code|otp|one[\s-]?time|verification|verify|passcode|pin|2fa|two[\s-]factor|security)\b/i.test(t)) return "";
        if (/\b(Claude|VS) Code\b/.test(t)) t = t.replace(/\b(Claude|VS) Code\b/g, "");
        const m = t.match(/(?:^|[^\w-])(\d{4,8}|\d{3}[\s-]\d{3})(?![\w-])/);
        return m ? m[1].replace(/[\s-]/g, "") : "";
    }
    function findLink(t) {
        const m = String(t).match(/https?:\/\/[^\s"'<>]+/);
        return m ? m[0] : "";
    }
    function timeText(ms) {
        const s = (Date.now() - ms) / 1000;
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " min";
        if (s < 86400) return Math.floor(s / 3600) + " h";
        if (s < 172800) return "yesterday";
        return Qt.formatDateTime(new Date(ms), "d MMM");
    }
    // An app icon: a theme icon name, or a file.
    function iconSource(name) {
        if (!name) return "";
        if (name.startsWith("/")) return "file://" + name;
        if (name.startsWith("file://")) return name;
        return Quickshell.iconPath(name.toLowerCase(), true) || Quickshell.iconPath(name, true);
    }

    // ---- What a click does ----

    // Clicking a card: the app's own default action if it has one (opens
    // the chat, the email, ...), else bring up the app's window.
    function activate(key) {
        const n = live[key];
        const e = find(key);
        if (!e) return;
        update(key, { read: true });
        removePopup(key);
        const def = n ? n.actions.find(a => a.identifier === "default") : null;
        if (def) { def.invoke(); return; }
        focusApp(e);
    }
    function focusApp(e) {
        const names = [e.desktopEntry, e.app].filter(x => x).map(x => x.toLowerCase().replace(/\.desktop$/, ""));
        for (const t of ToplevelManager.toplevels.values) {
            const id = String(t.appId || "").toLowerCase();
            if (id && names.some(nm => id === nm || id.endsWith("." + nm) || id.includes(nm))) { t.activate(); return; }
        }
    }
    function invokeAction(key, identifier) {
        const n = live[key];
        const a = n ? n.actions.find(x => x.identifier === identifier) : null;
        update(key, { read: true });
        if (a) a.invoke();
        if (!n || !n.resident) removePopup(key);
    }
    function reply(key, text) {
        const n = live[key];
        if (n && n.hasInlineReply && text) n.sendInlineReply(text);
        update(key, { read: true });
        removePopup(key);
    }
    // A code is kept out of clipboard history (--sensitive) and cleared
    // after a minute, if it's still what's on the clipboard.
    property string heldCode: ""
    function copyCode(key, code) {
        Quickshell.execDetached(["wl-copy", "--sensitive", "--", code]);
        heldCode = code;
        codeClear.restart();
        update(key, { read: true });
    }
    Timer { id: codeClear; interval: 60000; onTriggered: clipCheck.running = true }
    Process {
        id: clipCheck
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === notifs.heldCode && notifs.heldCode) Quickshell.execDetached(["wl-copy", "--clear"]);
                notifs.heldCode = "";
            }
        }
    }
    function openLink(key, url) {
        if (!/^https?:\/\//.test(url)) return;
        Quickshell.execDetached(["xdg-open", url]);
        update(key, { read: true });
        removePopup(key);
    }

    // ---- Popups ----
    //
    // What's on screen: { key, app, until (ms, 0 = stays), digest, count }.
    // A digest card has key "digest:<app>"; the do-not-disturb summary
    // "missed". The pointer over the popups holds them all.

    property var popups: []
    property int viewers: 0     // the panel is open
    property bool held: false
    readonly property int lowTime: 5000
    readonly property int normalTime: 8000

    function durationFor(e) {
        if (e.urgency === 2) return 0;
        const base = e.urgency === 0 ? lowTime : normalTime;
        return Math.min(30000, Math.max(base, e.requested));
    }
    function showPopup(e, silent) {
        const d = durationFor(e);
        popups = [{ key: e.key, app: e.app, until: d ? Date.now() + d : 0, digest: false, count: 1 }]
            .concat(popups.filter(p => p.key !== e.key));
        if (!silent) playSound(e.urgency === 2 ? settings.soundCritical : settings.soundNormal);
    }
    property var digestSounded: ({})    // app -> last sound time
    function showDigest(app, e, silent) {
        const key = "digest:" + app;
        const old = popups.find(p => p.key === key);
        const card = { key: key, app: app, until: Date.now() + normalTime, digest: true,
                       count: (old ? old.count : 0) + 1, latest: e.key };
        popups = [card].concat(popups.filter(p => p.key !== key));
        const last = digestSounded[app] ?? 0;
        if (!silent && Date.now() - last > 60000) {
            digestSounded[app] = Date.now();
            playSound(settings.soundNormal);
        }
    }
    function removePopup(key) {
        if (popups.some(p => p.key === key || p.latest === key))
            popups = popups.filter(p => p.key !== key && p.latest !== key);
    }
    function dismissPopup(key) {
        // Closing a popup only takes it off the screen: it stays in the
        // history (unread).
        removePopup(key);
    }
    function dismissNewest() { if (popups.length) removePopup(popups[0].key); }
    function dismissAllPopups() { popups = []; }

    // Held: when the pointer leaves, every deadline moves back by as long as
    // it was there.
    property real heldAt: 0
    onHeldChanged: {
        if (held) { heldAt = Date.now(); return; }
        const extra = Date.now() - heldAt;
        popups = popups.map(p => p.until ? Object.assign({}, p, { until: p.until + extra }) : p);
    }
    Timer {
        interval: 250
        repeat: true
        running: notifs.popups.length > 0 && !notifs.held
        onTriggered: {
            const now = Date.now();
            if (notifs.popups.some(p => p.until && p.until <= now))
                notifs.popups = notifs.popups.filter(p => !p.until || p.until > now);
        }
    }

    // ---- Do not disturb ----

    readonly property bool fullscreenNow: Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false
    property bool sharing: false
    property bool scheduleNow: false
    readonly property bool dndActive: settings.dnd
        || (settings.dndFullscreen && fullscreenNow)
        || (settings.dndScreenShare && sharing)
        || (settings.dndSchedule && scheduleNow)
    readonly property string dndReason: settings.dnd ? "on"
        : (settings.dndFullscreen && fullscreenNow) ? "something is fullscreen"
        : (settings.dndScreenShare && sharing) ? "the screen is shared"
        : (settings.dndSchedule && scheduleNow) ? "schedule" : ""
    property int missed: 0
    // When it ends: one card for everything that came in meanwhile.
    onDndActiveChanged: {
        if (dndActive || missed === 0) return;
        popups = [{ key: "missed", app: "", until: Date.now() + normalTime, digest: false, count: missed }]
            .concat(popups.filter(p => p.key !== "missed"));
        missed = 0;
    }
    function setDnd(on) { settings.dnd = on; }

    // Hyprland tells when a screen share starts and stops.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "screencast") notifs.sharing = String(event.data).startsWith("1");
        }
    }
    function inSchedule() {
        const d = new Date(), m = d.getHours() * 60 + d.getMinutes();
        const from = settings.dndFrom, to = settings.dndTo;
        return from <= to ? (m >= from && m < to) : (m >= from || m < to);
    }
    function minutesText(m) { return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0"); }

    // Once a minute: the schedule, snoozed notifications coming back, and
    // old history going away.
    Timer {
        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            notifs.scheduleNow = notifs.inSchedule();
            notifs.wakeSnoozed();
            notifs.prune();
        }
    }

    // ---- History actions ----

    readonly property int unread: entries.filter(e => !e.read && !e.transient && !e.snoozedUntil).length
    function markAllRead() {
        if (entries.some(e => !e.read)) { entries = entries.map(e => e.read ? e : Object.assign({}, e, { read: true })); saveSoon(); }
    }
    function togglePin(key) { const e = find(key); if (e) update(key, { pinned: !e.pinned }); }
    function snooze(key, until) { update(key, { snoozedUntil: until, read: true }); removePopup(key); }
    function unsnooze(key) { update(key, { snoozedUntil: 0 }); }
    // "Tomorrow morning" is 9:00.
    function tomorrowMorning() { const d = new Date(); d.setDate(d.getDate() + 1); d.setHours(9, 0, 0, 0); return d.getTime(); }
    function wakeSnoozed() {
        const now = Date.now();
        for (const e of entries.filter(x => x.snoozedUntil && x.snoozedUntil <= now)) {
            update(e.key, { snoozedUntil: 0, read: false, time: now });
            showPopup(find(e.key), false);
        }
    }
    function clearApp(app) {
        for (const e of entries.filter(x => x.app === app && !x.pinned)) if (live[e.key]) live[e.key].dismiss();
        entries = entries.filter(x => x.app !== app || x.pinned);
        popups = popups.filter(p => p.app !== app);
        saveSoon();
    }
    function clearAll() {
        for (const e of entries.filter(x => !x.pinned)) if (live[e.key]) live[e.key].dismiss();
        entries = entries.filter(x => x.pinned);
        popups = [];
        saveSoon();
    }
    function prune() {
        const cutoff = Date.now() - settings.keepDays * 86400000;
        const old = entries.filter(e => !e.pinned && !e.snoozedUntil && e.time < cutoff);
        if (old.length === 0 && entries.length <= 500) return;
        for (const e of old) if (live[e.key]) live[e.key].expire();
        entries = entries.filter(e => e.pinned || e.snoozedUntil || e.time >= cutoff).slice(0, 500);
        saveSoon();
    }

    // ---- Rules ----

    // { "<app>": { mode: "show" | "digest" | "quiet" | "mute", important: bool } }
    readonly property var rules: {
        try { return JSON.parse(settings.rulesJson); } catch (e) { return {}; }
    }
    function ruleFor(app) {
        const r = rules[app] ?? {};
        return { mode: r.mode ?? "show", important: r.important === true };
    }
    function setRule(app, change) {
        const all = Object.assign({}, rules);
        const r = Object.assign(ruleFor(app), change);
        if (r.mode === "show" && !r.important) delete all[app];
        else all[app] = r;
        settings.rulesJson = JSON.stringify(all);
    }
    readonly property var modeNames: ({ show: "Show", digest: "Digest", quiet: "Quiet", mute: "Mute" })

    // ---- Sounds ----

    // The freedesktop sound theme (home/desktop.nix installs it).
    readonly property string soundDir: "/etc/profiles/per-user/" + Quickshell.env("USER") + "/share/sounds/freedesktop/stereo/"
    readonly property var soundChoices: [
        { id: "message-new-instant", name: "Chime" },
        { id: "message", name: "Message" },
        { id: "bell", name: "Bell" },
        { id: "complete", name: "Complete" },
        { id: "dialog-information", name: "Info" },
        { id: "window-attention", name: "Attention" },
        { id: "dialog-warning", name: "Warning" },
        { id: "alarm-clock-elapsed", name: "Alarm" },
    ]
    function playSound(name) { if (settings.sound) preview(name); }
    function preview(name) {
        Quickshell.execDetached(["pw-play", "--volume", String(settings.soundVolume), soundDir + name + ".oga"]);
    }

    // ---- Saving ----

    FileView {
        path: notifs.stateDir + "/notifications.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        printErrors: false
        JsonAdapter {
            id: store
            property bool dnd: false
            property bool dndFullscreen: true
            property bool dndScreenShare: true
            property bool dndSchedule: false
            property int dndFrom: 22 * 60       // minutes after midnight
            property int dndTo: 7 * 60
            property string rulesJson: "{}"
            property bool sound: true
            property real soundVolume: 0.6
            property string soundNormal: "message-new-instant"
            property string soundCritical: "dialog-warning"
            property int keepDays: 7
        }
    }
    readonly property QtObject settings: store

    FileView {
        id: historyFile
        path: notifs.stateDir + "/notification-history.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                // Loaded entries have no live notification behind them.
                notifs.entries = saved.concat(notifs.entries.filter(e => !saved.some(s => s.key === e.key)));
            } catch (e) { }
            notifs.loaded = true;
            notifs.prune();
        }
        onLoadFailed: notifs.loaded = true
    }
    property bool loaded: false
    function saveSoon() { if (loaded) saveTimer.restart(); }
    Timer {
        id: saveTimer
        interval: 1000
        onTriggered: historyFile.setText(JSON.stringify(notifs.entries.filter(e => !e.transient)))
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", stateDir])

    // Asks the bell to open its panel (the "N while quiet" card does).
    signal panelWanted()

    // ---- Commands (key bindings, scripts) ----

    IpcHandler {
        target: "notifications"
        function dismiss(): void { notifs.dismissNewest(); }
        function dismissAll(): void { notifs.dismissAllPopups(); }
        function toggleDnd(): void { notifs.setDnd(!notifs.settings.dnd); }
        function unread(): int { return notifs.unread; }
        function panel(): void { notifs.panelWanted(); }
    }
}
