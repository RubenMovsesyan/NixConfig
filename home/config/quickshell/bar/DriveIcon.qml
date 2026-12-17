// Removable drives: shown only while one is plugged in (or its popup is
// open, from Super+Ctrl+D). In the accent color while one is mounted (eject
// it before pulling it out). Click: the drives popup (drives/DrivesPanel.qml).

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.drives

BarIcon {
    id: icon

    visible: Drives.list.length > 0 || panel.open
    text: "󰕓"
    color: Drives.anyMounted ? Theme.accent : Theme.foreground
    onClicked: panel.toggle()
    showTooltip: !panel.open
    tooltip: Drives.list.length === 0 ? "No drives"
        : Drives.list.map(d => d.name + (d.volumes.some(v => v.mountpoint) ? " (mounted)" : "")).join("\n")

    DrivesPanel { id: panel; anchorItem: icon }
    Connections {
        target: Drives
        // Only the bar on the screen in use (there's one bar per screen).
        function onPanelWanted() {
            if (icon.QsWindow.window?.screen?.name === Hyprland.focusedMonitor?.name) panel.toggle();
        }
    }
}
