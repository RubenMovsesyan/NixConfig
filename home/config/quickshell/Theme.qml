// Colors, font and sizes for every widget: `Theme.accent`, `Theme.font`...
//
// `pragma Singleton` makes this ONE shared object instead of a component you
// create: any file that does `import qs` can read Theme.<name>.
//
// The colors come from the current theme (my.theme in Nix): home/theme.nix
// writes them to ~/.local/share/my-theme/colors.json, from the theme's
// waybar/theme.css. FileView watches that file, so a rebuild with another
// theme recolors the bar without restarting it.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    // Font and sizes (same as the old waybar)
    readonly property string font: "CaskaydiaCove Nerd Font Mono"
    readonly property int fontSize: 12      // pixels
    readonly property int barHeight: 26

    // Bar background: 0 = fully transparent, 1 = solid theme background.
    readonly property real barOpacity: 0.0

    // Theme colors (a string like "#c9900f" turns into a color by itself)
    readonly property color background: colors.background
    readonly property color foreground: colors.foreground
    readonly property color accent: colors.accent
    readonly property color surface: colors.surface
    readonly property color red: colors.red
    readonly property color warm: colors.warm
    readonly property color green: colors.green

    FileView {
        path: Quickshell.env("HOME") + "/.local/share/my-theme/colors.json"
        watchChanges: true
        onFileChanged: reload()

        // Maps the JSON's keys onto these properties. The values here are
        // only used until the file is read (they're the dune theme).
        JsonAdapter {
            id: colors
            property string background: "#0d0b05"
            property string foreground: "#c8b07a"
            property string accent: "#c9900f"
            property string surface: "#1e1808"
            property string red: "#7a5a0e"
            property string warm: "#e8d040"
            property string green: "#8c7a2a"
        }
    }
}
