// Hyprland workspaces, like waybar's: 1-5 always, plus any other workspace
// that exists on this screen. Numbers, except the active one, which shows
// 󱓻 in the accent color; workspaces without windows are dimmed. Click one to
// go there.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

Row {
    id: root

    required property ShellScreen screen
    // Hyprland's view of this screen (its active workspace, ...)
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

    // Workspace numbers to show: 1-5, plus the ones that exist on this
    // screen. Re-evaluated whenever Hyprland's workspace list changes.
    readonly property var ids: {
        const ids = new Set([1, 2, 3, 4, 5]);
        for (const ws of Hyprland.workspaces.values)
            if (ws.id > 0 && ws.monitor === root.monitor)
                ids.add(ws.id);
        return [...ids].sort((a, b) => a - b);
    }

    spacing: 3   // waybar: margin 0 1.5px on each button

    Repeater {
        model: root.ids

        Item {
            id: button

            required property int modelData   // the workspace number
            // Hyprland's workspace object, or null if it doesn't exist yet
            readonly property HyprlandWorkspace workspace:
                Hyprland.workspaces.values.find(ws => ws.id === modelData) ?? null
            readonly property bool active: root.monitor?.activeWorkspace?.id === modelData
            readonly property bool empty: !workspace || workspace.toplevels.values.length === 0

            // waybar: padding 0 6px, min-width 9px
            implicitWidth: Math.max(label.implicitWidth, 9) + 12
            implicitHeight: root.height
            opacity: empty ? 0.5 : 1

            Text {
                id: label
                anchors.centerIn: parent
                text: button.active ? "󱓻" : String(button.modelData % 10)   // 10 shows as 0
                color: button.active ? Theme.accent : Theme.foreground
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (button.workspace)
                        button.workspace.activate();
                    // A workspace that doesn't exist yet (e.g. an empty 4):
                    // ask Hyprland directly. With a Lua config, Hyprland
                    // expects a Lua dispatcher.
                    else if (Hyprland.usingLua)
                        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${button.modelData} })`);
                    else
                        Hyprland.dispatch(`workspace ${button.modelData}`);
                }
            }
        }
    }
}
