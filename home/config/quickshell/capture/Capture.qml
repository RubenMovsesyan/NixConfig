// Screenshots (and, from step 6, recordings): the capture menu's state and
// the last shot. The capturing itself is home/bin/screenshot (freeze,
// select, grim, clipboard), which then calls `qs ipc call capture shot`.
//
//   Super+Ctrl+P   screenshot smart (drag a region or click a window)
//   Super+Shift+P  the capture menu (CaptureMenu.qml)
// Afterwards a thumbnail (Thumbnail.qml): Edit (Satty), Save, Close.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.status

Singleton {
    id: capture

    // Saved shots go here for now (the home folder's layout is still open,
    // NOTES.md).
    readonly property string saveDir: Quickshell.env("HOME") + "/Pictures/Screenshots"

    // The menu, and its switches: both reset every time it opens.
    property bool menuOpen: false
    property bool alsoSave: false
    property bool pointer: false
    function openMenu() { alsoSave = false; pointer = false; menuOpen = true; }

    // Capture: the menu closes first, so it isn't in the picture.
    function take(mode) {
        menuOpen = false;
        const args = ["screenshot", mode];
        if (alsoSave) args.push("--save");
        if (pointer) args.push("--pointer");
        later.args = args;
        later.restart();
    }
    Timer { id: later; property var args: []; interval: 250; onTriggered: Quickshell.execDetached(args) }

    // ---- The last shot (the thumbnail shows it) ----
    property string file: ""        // the picture, in $XDG_RUNTIME_DIR/screenshots
    property string saved: ""       // where it was saved, if it was
    property int serial: 0          // a new shot (restarts the thumbnail)
    signal hideThumbnail()          // a new capture starts: not in the picture
    property bool thumbnailShown: false

    function shot(path, savedPath) {
        file = path;
        saved = savedPath;
        serial++;
    }
    function save() {
        if (saved || !file) return;
        const target = saveDir + "/" + file.split("/").pop();
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && cp "$2" "$3"', "sh", saveDir, file, target]);
        saved = target;
        Status.show("󰄀", "Saved to Pictures/Screenshots");
    }
    // Satty: draw on it. Ctrl+C copies the result (and closes), Ctrl+S
    // saves it to the screenshots folder.
    function edit() {
        if (!file) return;
        Quickshell.execDetached(["satty", "--filename", file,
            "--output-filename", saveDir + "/screenshot-%Y-%m-%d_%H-%M-%S-edited.png",
            "--copy-command", "wl-copy --type image/png",
            "--early-exit", "--actions-on-enter", "save-to-clipboard",
            "--initial-tool", "arrow"]);
    }
    function openSaved() { if (saved) Quickshell.execDetached(["xdg-open", saveDir]); }

    IpcHandler {
        target: "capture"
        function menu(): void { capture.menuOpen ? capture.menuOpen = false : capture.openMenu(); }
        function shot(path: string, saved: string): void { capture.shot(path, saved); }
        // true if a thumbnail was on screen (the script then waits for it
        // to slide away).
        function hide(): bool { const was = capture.thumbnailShown; capture.hideThumbnail(); return was; }
    }
}
