// The bell: notifications. A dot with the number of unread ones; a crossed
// bell while do-not-disturb is on (by hand or automatically).
// Click: the panel (notifications/NotificationPanel.qml). Right-click:
// do-not-disturb on/off.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.notifications
import qs.ui

BarIcon {
    id: icon

    text: Notifs.dndActive ? "󰂛" : "󰂚"
    color: Notifs.dndActive ? Theme.warm : Theme.foreground
    onClicked: panel.toggle()
    onRightClicked: Notifs.setDnd(!Notifs.settings.dnd)
    showTooltip: !panel.open
    tooltip: (Notifs.unread ? Notifs.unread + " unread" : "No unread notifications")
        + (Notifs.dndActive ? "\nDo not disturb" + (Notifs.settings.dnd ? "" : ": " + Notifs.dndReason) : "")

    // Unread count, as a small mark.
    Label {
        visible: Notifs.unread > 0
        text: Notifs.unread > 9 ? "9+" : Notifs.unread
        font.pixelSize: Theme.fontSize - 4
        font.bold: true
        color: Theme.accent
        anchors.left: parent.right
        anchors.top: parent.top
        anchors.leftMargin: -3
        anchors.topMargin: 2
    }

    NotificationPanel { id: panel; anchorItem: icon }
    Connections {
        target: Notifs
        // Only the bar on the screen in use (there's one bar per screen).
        function onPanelWanted() {
            if (icon.QsWindow.window?.screen?.name === Hyprland.focusedMonitor?.name) panel.open = true;
        }
    }
}
