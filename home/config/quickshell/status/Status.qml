// Short messages from our own widgets ("Connected to TestNet", "Battery
// low"): not notifications (they'd pile up in the history), but a small
// pill that slides out from under the clock, stays a moment and slides
// back (bar/Clock.qml). One at a time; more wait their turn.
//
//   Status.show("󰖩", "Connected to TestNet")       from QML
//   Status.show("󰀦", "Couldn't join", true)         warn: in the warm color
//   qs ipc call status message 󰖔 "Night light on"  from scripts
//   qs ipc call status color "#c9900f"             a colour dot + "Copied #c9900f"
//                                                  (home/bin/colorpicker)

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: status

    property var queue: []
    property var current: null      // { icon, text, warn, swatch }
    property bool shown: false      // out (the pill slides on this)

    // swatch: a colour, shown as a dot instead of the icon.
    function show(icon, text, warn, swatch) {
        const m = { icon: icon, text: text, warn: warn === true, swatch: swatch ?? "" };
        // The same message twice in a row is once.
        if (current && current.text === text || queue.some(q => q.text === text)) return;
        queue = queue.concat([m]);
        if (!current) next();
    }
    function next() {
        if (queue.length === 0) { current = null; return; }
        current = queue[0];
        queue = queue.slice(1);
        shown = true;
        hold.restart();
    }
    // Out for 3 seconds (a bit longer for long ones), back in, then the next.
    Timer {
        id: hold
        interval: 3000 + Math.min(2000, (status.current?.text.length ?? 0) * 30)
        onTriggered: { status.shown = false; gap.restart(); }
    }
    Timer { id: gap; interval: 450; onTriggered: status.next() }

    IpcHandler {
        target: "status"
        function message(icon: string, text: string): void { status.show(icon, text, false); }
        function color(hex: string): void { status.show("", "Copied " + hex, false, hex); }
    }
}
