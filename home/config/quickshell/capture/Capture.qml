// Screenshots and screen recordings: the capture menu's state, the last
// shot or recording, and whether a recording is running. The capturing
// itself is done by scripts: home/bin/screenshot (freeze, select, grim,
// clipboard) and home/bin/record (gpu-screen-recorder), which report back
// through `qs ipc call capture ...`.
//
//   Super+Ctrl+P   screenshot: drag a region or click a window
//   Super+Ctrl+R   record the same way; again = stop
//   Super+Shift+P  the capture menu (CaptureMenu.qml)
// Afterwards a thumbnail (Thumbnail.qml). While recording: a red dot and
// timer by the clock (bar/RecordIndicator.qml).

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

    // The menu, and its switches: all reset every time it opens.
    property bool menuOpen: false
    property bool alsoSave: false
    property bool pointer: false
    property bool desktopSound: true
    property bool microphone: false
    function openMenu() {
        alsoSave = false; pointer = false;
        desktopSound = true; microphone = false;
        menuOpen = true;
    }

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

    // Text or a QR code from the screen (home/bin/screen-text).
    function readText() {
        menuOpen = false;
        later.args = ["screen-text"];
        later.restart();
    }

    // ---- The last shot or recording (the thumbnail shows it) ----
    property string kind: "image"   // or "video"
    property string file: ""        // the picture (in $XDG_RUNTIME_DIR/screenshots) or the video
    property string still: ""       // a video: a frame from it, for the thumbnail
    property string saved: ""       // where it was saved, if it was
    property int serial: 0          // a new shot (restarts the thumbnail)
    signal hideThumbnail()          // a new capture starts: not in the picture
    property bool thumbnailShown: false

    function shot(path, savedPath) {
        kind = "image";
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

    // ---- Recording ----
    property bool recording: false
    property bool paused: false
    property string recorder: ""     // "gsr", or "wf" (the VM: no pause)
    // The time: what ran before the last pause, plus since it resumed.
    property real runStart: 0
    property real runBefore: 0
    property real now: Date.now()
    readonly property int seconds: recording ? Math.floor((runBefore + (paused ? 0 : now - runStart)) / 1000) : 0
    Timer { interval: 250; repeat: true; running: capture.recording && !capture.paused; onTriggered: capture.now = Date.now() }
    function timeText(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }

    function record(mode) {
        menuOpen = false;
        const args = ["record", "start", mode];
        if (desktopSound) args.push("--desktop");
        if (microphone) args.push("--mic");
        later.args = args;
        later.restart();
    }
    function stopRecording() { Quickshell.execDetached(["record", "stop"]); menuOpen = false; }
    function togglePause() { Quickshell.execDetached(["record", "pause"]); }

    function recStarted(path, tool) {
        recording = true; paused = false; recorder = tool;
        runBefore = 0; runStart = Date.now(); now = runStart;
    }
    function recPaused(on) {
        if (on === paused) return;
        if (on) runBefore += Date.now() - runStart;
        else runStart = Date.now();
        paused = on;
        now = Date.now();
    }
    function recStopped(path, thumb) {
        recording = false; paused = false;
        kind = "video";
        file = path;
        still = thumb;
        saved = path;
        serial++;
    }
    // A recording's thumbnail buttons.
    function openVideo() { Quickshell.execDetached(["xdg-open", file]); }
    function showInFolder() {
        // Nautilus selects the file in its folder.
        Quickshell.execDetached(["nautilus", "--select", file]);
    }
    function makeGif() {
        Status.show("󰵸", "Making the GIF…");
        Quickshell.execDetached(["record", "gif", file]);
    }
    function trashVideo() {
        Quickshell.execDetached(["gio", "trash", file]);
        Status.show("󰩹", "Recording moved to the trash");
        file = "";
    }

    IpcHandler {
        target: "capture"
        function menu(): void { capture.menuOpen ? capture.menuOpen = false : capture.openMenu(); }
        function shot(path: string, saved: string): void { capture.shot(path, saved); }
        function recStarted(path: string, tool: string): void { capture.recStarted(path, tool); }
        function recPaused(on: bool): void { capture.recPaused(on); }
        function recStopped(path: string, thumb: string): void { capture.recStopped(path, thumb); }
        // true if a thumbnail was on screen (the script then waits for it
        // to slide away).
        function hide(): bool { const was = capture.thumbnailShown; capture.hideThumbnail(); return was; }
    }
}
