// The top bar, a copy of the old waybar: workspaces on the left, the clock
// in the middle, status icons on the right. One bar per screen.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

// Variants: one copy of what's inside for every item of `model`, here every
// screen; screens plugged in or out get a bar added or removed.
Variants {
    model: Quickshell.screens

    // PanelWindow: a window docked to screen edges (Wayland layer shell).
    // It reserves its height, so windows don't go under it.
    PanelWindow {
        id: bar

        required property ShellScreen modelData   // this copy's screen
        screen: modelData

        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.barHeight
        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, Theme.barOpacity)

        Workspaces {
            screen: bar.modelData
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.top: parent.top
            anchors.bottom: parent.bottom
        }

        Clock {
            screen: bar.modelData
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 2.5   // waybar: margin-left 5px
        }

        // Right side, in waybar's order. Layout margins copy its CSS.
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            spacing: 0

            Tray {}
            DriveIcon { Layout.rightMargin: 17 }
            BellIcon { Layout.rightMargin: 17 }
            BluetoothIcon { Layout.rightMargin: 17 }
            NetworkIcon { Layout.rightMargin: 13 }
            VolumeIcon { Layout.leftMargin: 7.5; Layout.rightMargin: 7.5 }
            BarIcon {
                // CPU: just an icon that opens btop
                text: "󰍛"
                command: "launch-tui.sh btop"
                Layout.leftMargin: 7.5
                Layout.rightMargin: 7.5
            }
            PowerIcon { Layout.leftMargin: 7.5; Layout.rightMargin: 7.5 }
            DisplayIcon { Layout.leftMargin: 7.5; Layout.rightMargin: 7.5 }
        }
    }
}
