// The Bluetooth popup, opened by clicking the bar's Bluetooth icon (the
// window itself, placement and closing are ui/BarPopup.qml's).
//
// Top to bottom: status + on/off, "visible to other devices", my devices
// (steady order), then new devices last, in a box of fixed height, so
// devices found while searching never move anything else.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui

BarPopup {
    id: panel
    name: "bluetooth"

    onOpenChanged: Bt.viewers += open ? 1 : -1
    Component.onDestruction: if (open) Bt.viewers -= 1

    // -- Status + on/off --
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            text: !Bt.enabled ? "󰂲" : Bt.connected.length > 0 ? "󰂱" : "󰂯"
            font.pixelSize: Theme.fontSize + 6
            color: Theme.accent
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Bluetooth"; font.bold: true; Layout.fillWidth: true }
            Label {
                Layout.fillWidth: true
                text: Bt.blocked ? "Blocked (airplane mode or a key)"
                    : Bt.switching ? "Switching…"
                    : !Bt.enabled ? "Off"
                    : Bt.connected.length === 0 ? "On"
                    : `On · ${Bt.connected.length} connected`
                color: Bt.blocked ? Theme.warm : Theme.foreground
                opacity: Bt.blocked ? 1 : 0.6
            }
        }
        Toggle {
            checked: Bt.enabled
            enabled: !Bt.blocked && !Bt.switching
            onToggled: on => Bt.setEnabled(on)
        }
    }

    // -- Visible to other devices --
    RowLayout {
        visible: Bt.enabled
        Layout.fillWidth: true
        Layout.topMargin: 4
        Label {
            Layout.fillWidth: true
            text: Bt.visibleToOthers ? "Visible to other devices (3 min)" : "Visible to other devices"
            opacity: 0.8
        }
        Toggle {
            checked: Bt.visibleToOthers
            onToggled: on => Bt.setVisible(on)
        }
    }

    // -- My devices --
    Heading { visible: Bt.enabled; text: "My devices" }
    Repeater {
        model: ScriptModel { values: Bt.enabled ? Bt.myDevices : [] }
        delegate: BtRow {}
    }
    Label {
        visible: Bt.enabled && Bt.myDevices.length === 0
        text: "No devices yet: search below to add one."
        opacity: 0.6
    }

    // -- New devices: last, fixed height --
    RowLayout {
        visible: Bt.enabled
        Layout.fillWidth: true
        Layout.topMargin: 6
        Label { text: "New devices"; font.bold: true; Layout.fillWidth: true }
        PillButton {
            text: Bt.searching ? `Stop · ${Bt.searchLeft}s` : "Search"
            highlighted: !Bt.searching
            onClicked: Bt.search(!Bt.searching)
        }
    }
    Item {
        visible: Bt.enabled
        Layout.fillWidth: true
        Layout.preferredHeight: 5 * 28    // room for five devices; scrolls past that

        ListView {
            anchors.fill: parent
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: Bt.newDevices }
            delegate: BtRow {}
        }
        Label {
            anchors.centerIn: parent
            visible: Bt.newDevices.length === 0
            text: Bt.searching ? "Searching…" : "Press Search to find devices nearby"
            opacity: 0.6
        }
    }
    Expander {
        visible: Bt.enabled && Bt.hiddenCount > 0
        title: Bt.showUnnamed ? "Hide unnamed devices" : `Show ${Bt.hiddenCount} unnamed device${Bt.hiddenCount === 1 ? "" : "s"}`
        expanded: Bt.showUnnamed
        onExpandedChanged: Bt.showUnnamed = expanded
    }
}
