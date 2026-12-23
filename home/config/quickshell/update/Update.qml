// Is this machine's config out of date? (NOTES.md, "Update reminders".)
// The answer comes from home/bin/nixconfig-status, which writes it to
// ~/.cache/nixconfig/status; this follows that file, so a check run from
// anywhere (a new shell, rebuild, nixconfig-update) shows at once. It also
// runs a check itself a minute after login and then every hour. The bar's
// icon (bar/UpdateIcon.qml) shows while there's something to do; clicking
// it runs nixconfig-update in a floating terminal.
//
// One notification per new set of commits from GitHub ("behind"). Not for
// "not rebuilt" or "unpushed": those follow every commit made here.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: update

    property int behind: 0       // commits on GitHub this checkout doesn't have
    property int notbuilt: 0     // commits the running build isn't from
    property int unpushed: 0     // commits here GitHub doesn't have
    property var commits: []     // [{ state, hash, message }], newest first
    readonly property bool pending: behind > 0 || notbuilt > 0 || unpushed > 0

    readonly property string home: Quickshell.env("HOME")

    // A floating terminal (the btop window's rule: floating-tui-*) that
    // closes when the update worked, and waits on an error.
    function run() {
        Quickshell.execDetached(["launch-tui.sh", "nixconfig-update", "--wait-on-error"]);
    }

    function check() {
        if (!checker.running) checker.running = true;
    }

    // The status file: "key value" lines, then "commit <state> <hash> <message>".
    function parse(text) {
        let b = 0, n = 0, u = 0;
        const list = [];
        for (const line of text.split("\n")) {
            const sp = line.indexOf(" ");
            if (sp < 0) continue;
            const key = line.slice(0, sp), rest = line.slice(sp + 1);
            if (key === "behind") b = parseInt(rest) || 0;
            else if (key === "notbuilt") n = parseInt(rest) || 0;
            else if (key === "unpushed") u = parseInt(rest) || 0;
            else if (key === "commit") {
                const parts = rest.split(" ");
                list.push({ state: parts[0], hash: parts[1], message: parts.slice(2).join(" ") });
            }
        }
        behind = b; notbuilt = n; unpushed = u; commits = list;
        maybeNotify();
    }

    // Once per newest GitHub commit, remembered across restarts.
    function maybeNotify() {
        const newest = commits.find(c => c.state === "behind");
        if (!newest || notified.text().trim() === newest.hash) return;
        notified.setText(newest.hash + "\n");
        Quickshell.execDetached(["notify-send", "-a", "Config", "-i", "system-software-update",
            behind === 1 ? "A config update is on GitHub" : behind + " config updates are on GitHub",
            newest.message + (behind > 1 ? "\n…and " + (behind - 1) + " more" : "")
                + "\nClick the update icon by the clock to update."]);
    }

    FileView {
        id: file
        path: update.home + "/.cache/nixconfig/status"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: update.parse(text())
        printErrors: false   // no check has run yet: nothing to show
    }

    FileView {
        id: notified
        path: update.home + "/.local/state/quickshell/update-notified"
        blockLoading: true
        printErrors: false
    }

    Process {
        id: checker
        command: ["nixconfig-status", "check"]
        // The file watch picks up the answer; read it again anyway, in case
        // the file was new (nothing to watch before it existed).
        onExited: file.reload()
    }

    // A minute after login (the network may not be up at once), then hourly.
    Timer {
        interval: 60 * 1000
        running: true
        onTriggered: update.check()
    }
    Timer {
        interval: 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: update.check()
    }
}
