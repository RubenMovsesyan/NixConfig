//@ pragma UseQApplication
// (QApplication mode: the tray apps' right-click menus, bar/Tray.qml, are
// "platform menus", which need it. Pragmas go first in the root file.)
//
// Quickshell's entry point: everything the shell shows starts here.
// Started by Hyprland (home/config/hypr/autostart.lua) with `qs`.
//
// WARNING, in every .qml file: no curly braces in comments ABOVE the imports.
// Quickshell stops reading imports at the first line containing one, so a
// folder imported after it is never found ("module qs.x is not installed").

import Quickshell
import qs.bar
import qs.fingerprint
import qs.notifications
import qs.capture
import qs.osd
import qs.display
import qs.startup

// This folder is linked live into ~/.config/quickshell: save a file and
// Quickshell reloads it. Each widget is its own .qml file; a file named
// Foo.qml is used as `Foo { }`. Files in a subfolder are imported with
// `import qs.<folder>`, files here with `import qs`.
//
// QML in short: `Type { property: value }` creates an object. A value that
// mentions other properties is a *binding*: it is re-evaluated whenever
// they change (that's how the clock and icons update by themselves).

ShellRoot {
    Bar {}
    Osd {}     // volume / brightness popup (osd/Osd.qml)
    CaptureMenu {}  // screenshots: Super+Alt+P (capture/)
    DisplaySettings {}   // monitors: `qs ipc call display settings` (display/)
    StartupCover {}      // the loading cover after login, once (startup/)
    Thumbnail {}
    Popups {}  // notification popups (notifications/); the bell opens the history
    FingerprintDialog {}   // `qs ipc call fingerprint open` (fingerprint/)
}
