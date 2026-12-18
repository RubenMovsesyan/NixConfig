// Fingerprints: which fingers are enrolled, and enrolling, testing and
// removing them, through fprintd's own commands (fprintd-list, -enroll,
// -verify, -delete). Used by FingerprintDialog.qml.
//
// Enrolling and removing need your password (fprintd's rule: the person at
// the machine, proving it's them): the polkit agent asks for it once, then
// fprintd remembers it for a few minutes.

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: fp

    // fprintd's names, in the order the dialog shows them.
    readonly property var leftHand: ["left-thumb", "left-index-finger", "left-middle-finger", "left-ring-finger", "left-little-finger"]
    readonly property var rightHand: ["right-thumb", "right-index-finger", "right-middle-finger", "right-ring-finger", "right-little-finger"]
    // "right-index-finger" -> "Index"
    function shortName(f) {
        const n = f.replace(/^(left|right)-/, "").replace(/-finger$/, "");
        return n.charAt(0).toUpperCase() + n.slice(1);
    }
    // "right-index-finger" -> "right index finger"
    function longName(f) { return f.replace(/-/g, " "); }

    // ---- The reader and what's enrolled ----

    property bool loaded: false
    property bool hasReader: false
    property string deviceName: ""
    property int stages: 0            // touches needed to enroll (0 = unknown)
    property var enrolled: []
    function isEnrolled(f) { return enrolled.indexOf(f) >= 0; }

    function refresh() { listProc.running = true; }

    Process {
        id: listProc
        // fprintd-list prints e.g.
        //   Using device /net/reactivated/Fprint/Device/0
        //   Fingerprints for user <user> on Synaptics Sensors (press):
        //    - #0: right-index-finger
        // or "User <user> has no fingers enrolled for ...", or "No devices
        // available". The number of touches is a property of the device.
        command: ["sh", "-c", `
            out=$(fprintd-list "$USER" 2>&1); echo "$out"
            dev=$(echo "$out" | sed -n 's/^Using device //p' | head -1)
            [ -n "$dev" ] && echo "stages: $(busctl --system get-property net.reactivated.Fprint "$dev" net.reactivated.Fprint.Device num-enroll-stages 2>/dev/null)"
            true`]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text;
                fp.hasReader = /Using device /.test(t);
                const name = t.match(/ on (.+) \(\w+\):/) || t.match(/enrolled for (.+?)\.?\n/);
                fp.deviceName = name ? name[1] : "";
                const st = t.match(/stages: i (\d+)/);
                fp.stages = st ? parseInt(st[1]) : 0;
                // (No String.matchAll in Quickshell's JavaScript: a loop.)
                const re = / - #\d+: (\S+)/g, found = [];
                let m;
                while ((m = re.exec(t)) !== null) found.push(m[1]);
                fp.enrolled = found;
                fp.loaded = true;
                fp.updateLauncher();
            }
        }
    }

    // ---- The launcher entry ----
    //
    // "Fingerprints" in the app launcher (walker) only on machines with a
    // reader: a .desktop file, written when fprintd finds one and removed
    // when it doesn't. (Nix can't decide this: it builds before seeing the
    // hardware.) Checked at login.

    Component.onCompleted: refresh()
    readonly property string launcherFile: Quickshell.env("HOME") + "/.local/share/applications/fingerprints.desktop"
    function updateLauncher() {
        launcherProc.command = hasReader
            ? ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", launcherFile, [
                "[Desktop Entry]",
                "Type=Application",
                "Name=Fingerprints",
                "Comment=Add, test or remove fingerprints",
                "Exec=qs ipc call fingerprint open",
                "Icon=auth-fingerprint-symbolic",
                "Categories=Settings;",
              ].join("\n")]
            : ["rm", "-f", launcherFile];
        launcherProc.running = true;
    }
    Process { id: launcherProc }

    // ---- What's happening now ----
    //
    // action: "" (nothing), "enroll", "verify", "delete"
    // phase:  "waiting" (for the password or the reader), "scanning",
    //         then "done" or "failed" (message says why)

    property string action: ""
    property string finger: ""
    property string phase: ""
    property int stage: 0             // touches accepted so far (enroll)
    property string message: ""
    readonly property bool busy: action !== "" && (phase === "waiting" || phase === "scanning")

    function start(a, f, cmd) {
        action = a; finger = f; phase = "waiting"; stage = 0;
        message = a === "verify" ? "Starting…" : "Waiting for permission… (enter your password if asked)";
        proc.command = cmd;
        proc.running = true;
    }
    // stdbuf -oL: print each line as it happens (fprintd's tools buffer
    // their output when it goes to a program instead of a terminal).
    function enroll(f) { start("enroll", f, ["stdbuf", "-oL", "fprintd-enroll", "-f", f]); }
    function verify(f) { start("verify", f, ["stdbuf", "-oL", "fprintd-verify", "-f", f]); }
    function remove(f) { start("delete", f, ["fprintd-delete", Quickshell.env("USER"), "-f", f]); }
    function removeAll() { start("delete", "", ["fprintd-delete", Quickshell.env("USER")]); }
    function cancel() {
        if (proc.running) proc.running = false;    // fprintd lets go of the reader when the command exits
        action = ""; phase = ""; message = "";
    }
    // Back to the list after a result.
    function dismiss() { if (!busy) { action = ""; phase = ""; message = ""; } }

    function finish(ok, text) {
        phase = ok ? "done" : "failed";
        message = text;
        refresh();
    }

    // fprintd's results, in words.
    readonly property var enrollMessages: ({
        "enroll-stage-passed": "Good. Lift your finger and touch again.",
        "enroll-retry-scan": "Didn't catch that. Touch again.",
        "enroll-swipe-too-short": "Too short. Touch again, a bit longer.",
        "enroll-finger-not-centered": "Not centered. Touch again, in the middle of the reader.",
        "enroll-remove-and-retry": "Lift your finger, then touch again.",
    })
    readonly property var enrollFailures: ({
        "enroll-failed": "Enrolling failed. Try again.",
        "enroll-data-full": "The reader has no room for more fingerprints.",
        "enroll-duplicate": "That fingerprint is already enrolled (as another finger).",
        "enroll-disconnected": "The reader was disconnected.",
        "enroll-unknown-error": "Something went wrong in the reader. Try again.",
    })
    readonly property var verifyMessages: ({
        "verify-retry-scan": "Didn't catch that. Touch again.",
        "verify-swipe-too-short": "Too short. Touch again.",
        "verify-finger-not-centered": "Not centered. Touch again.",
        "verify-remove-and-retry": "Lift your finger, then touch again.",
    })

    function handleLine(line) {
        if (/^Enrolling |^Verifying: /.test(line)) {
            fp.phase = "scanning";
            fp.message = fp.action === "enroll"
                ? "Touch the reader with your " + longName(fp.finger) + "."
                : "Touch the reader to test your " + longName(fp.finger) + ".";
            return;
        }
        let m = line.match(/^Enroll result: (\S+)/);
        if (m) {
            const r = m[1];
            if (r === "enroll-completed") { fp.stage = Math.max(fp.stage, fp.stages); fp.finish(true, "Enrolled. You can unlock with this finger now."); }
            else if (fp.enrollFailures[r]) fp.finish(false, fp.enrollFailures[r]);
            else {
                if (r === "enroll-stage-passed") fp.stage++;
                fp.message = fp.enrollMessages[r] ?? r;
            }
            return;
        }
        m = line.match(/^Verify result: (\S+)/);
        if (m) {
            const r = m[1];
            if (r === "verify-match") fp.finish(true, "It's a match.");
            else if (r === "verify-no-match") fp.finish(false, "Not a match. (That wasn't the " + longName(fp.finger) + "?)");
            else if (fp.verifyMessages[r]) fp.message = fp.verifyMessages[r];
            else fp.finish(false, "The reader reported: " + r);
            return;
        }
        // Errors (on stderr): no permission (password cancelled), reader busy, ...
        if (/Not ?Authorized|PermissionDenied/i.test(line)) fp.finish(false, "Not allowed: the password was cancelled or wrong.");
        else if (/AlreadyInUse|already in use/i.test(line)) fp.finish(false, "The reader is busy (the lock screen or another app is using it).");
        else if (/Impossible|failed|Failed|error/.test(line) && fp.phase !== "done") fp.finish(false, line);
    }

    Process {
        id: proc
        stdout: SplitParser { onRead: line => fp.handleLine(line) }
        stderr: SplitParser { onRead: line => fp.handleLine(line) }
        onExited: (code) => {
            if (fp.action === "delete" && fp.phase === "waiting")
                fp.finish(code === 0, code === 0
                    ? (fp.finger ? "Removed your " + fp.longName(fp.finger) + "." : "Removed all fingerprints.")
                    : "Couldn't remove: the password was cancelled or wrong.");
            else if (fp.busy)    // ended without a result
                fp.finish(false, code === 0 ? "Stopped." : "It stopped before finishing (exit code " + code + ").");
        }
    }
}
