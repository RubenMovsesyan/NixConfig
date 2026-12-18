// A popup that opens under a bar icon: a small layer-shell window (like
// the bar) with a card inside. Clicking outside it, clicking the icon again
// or pressing Escape closes it. Whatever is put inside a BarPopup goes into
// the card's column, top to bottom.
//
// Used by network/NetworkPanel.qml and bluetooth/BluetoothPanel.qml.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

PanelWindow {
    id: popup

    required property Item anchorItem   // the bar icon it opens from
    property bool open: false
    property string name: "popup"       // for Hyprland rules: quickshell-<name>
    default property alias content: column.data

    // The Choice (ui/Choice.qml) whose choices are showing, and which slot.
    property var openChoice: null
    property int openSlot: -1

    function toggle() { open = !open; }
    function close() { open = false; }

    // ---- Window: under the bar, centered on the icon ----

    screen: anchorItem.QsWindow.window?.screen ?? null
    visible: open
    color: "transparent"
    implicitWidth: 340
    implicitHeight: card.implicitHeight

    anchors.top: true
    anchors.right: true
    exclusiveZone: 0                     // placed below the bar, reserves nothing
    margins.top: 6
    property real rightMargin: 6
    margins.right: rightMargin

    WlrLayershell.namespace: "quickshell-" + name
    WlrLayershell.layer: WlrLayer.Overlay
    // Keyboard: take it for a moment when opening (so Escape works right
    // away), then only when clicked, so the rest of the desktop keeps it.
    property bool grabKeys: false
    WlrLayershell.keyboardFocus: grabKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    Timer { id: grabKeysTimer; interval: 200; onTriggered: popup.grabKeys = false }

    // (A Connections object rather than onOpenChanged, so a popup built on
    // this one can have its own onOpenChanged too.)
    Connections {
        target: popup
        function onOpenChanged() {
            if (!popup.open) { popup.openChoice = null; return; }
            // Center under the icon (bar coordinates = the screen's).
            const bar = popup.anchorItem.QsWindow.window;
            const center = popup.anchorItem.mapToItem(bar.contentItem, popup.anchorItem.width / 2, 0).x;
            popup.rightMargin = Math.max(6, bar.width - center - popup.implicitWidth / 2);
            popup.grabKeys = true;
            grabKeysTimer.restart();
        }
    }

    // Clicking anywhere outside the popup and the bar closes it.
    HyprlandFocusGrab {
        active: popup.open
        windows: [popup, popup.anchorItem.QsWindow.window]
        onCleared: popup.close()
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.close()

        Rectangle {
            id: card
            width: parent.width
            implicitHeight: column.implicitHeight + 24
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            ColumnLayout {
                id: column
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6
            }
        }
    }
}
