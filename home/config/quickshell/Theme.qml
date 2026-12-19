// Colors, font and sizes for every widget: `Theme.accent`, `Theme.font`...
//
// `pragma Singleton` makes this ONE shared object instead of a component you
// create: any file that does `import qs` can read Theme.<name>.
//
// Everything comes from the current theme (themes/<name>, my.theme in Nix):
// home/theming/quickshell.nix writes it to ~/.local/share/my-theme/theme.json.
// A rebuild replaces that file (a link into the Nix store) rather than
// changing it, which FileView's watch doesn't see, so the rebuild calls
// `qs ipc call theme reload` (IpcHandler below) to restyle the bar.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    // Font and sizes
    readonly property string font: theme.font
    readonly property int fontSize: theme.bar.fontSize      // pixels
    readonly property int barHeight: theme.bar.height
    // The blurred wallpaper (boot menu, splash, login, lock, startup cover).
    readonly property string wallpaperBlurred: theme.wallpaperBlurred

    // Bar background: 0 = fully transparent, 1 = solid theme background.
    readonly property real barOpacity: theme.bar.opacity

    // Theme colors (a string like "#c9900f" turns into a color by itself)
    readonly property color background: theme.colors.background
    readonly property color foreground: theme.colors.foreground
    readonly property color accent: theme.colors.accent
    readonly property color surface: theme.colors.surface
    readonly property color red: theme.colors.red
    readonly property color warm: theme.colors.warm
    readonly property color green: theme.colors.green
    readonly property color teal: theme.colors.teal
    readonly property color blue: theme.colors.blue
    readonly property color purple: theme.colors.purple

    // How the clock's pill and the notification popups slide in: an easing
    // curve by name ("OutCubic", "OutBack"...) turned into QML's value with
    // Easing[name], and durations in ms.
    readonly property int slideEasing: Easing[theme.slide.easing] ?? Easing.OutCubic
    readonly property int slidePill: theme.slide.pill
    readonly property int slidePopups: theme.slide.popups

    IpcHandler {
        target: "theme"
        function reload(): void { file.reload() }
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/share/my-theme/theme.json"
        watchChanges: true
        onFileChanged: reload()

        // Maps the JSON's keys onto these properties (a JSON object is a
        // `var`). The values here are only used until the file is read
        // (they're the dune theme).
        JsonAdapter {
            id: theme
            property string font: "CaskaydiaCove Nerd Font Mono"
            property string wallpaperBlurred: ""
            property var bar: ({ height: 26, fontSize: 12, opacity: 0.0 })
            property var slide: ({ easing: "OutCubic", pill: 320, popups: 220 })
            property var colors: ({
                background: "#0d0b05", foreground: "#c8b07a", accent: "#c9900f",
                surface: "#1e1808", red: "#7a5a0e", warm: "#e8d040",
                green: "#8c7a2a", teal: "#4a8c6a", blue: "#5d87a8", purple: "#875d87"
            })
        }
    }
}
