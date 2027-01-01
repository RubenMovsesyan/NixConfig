// Battery (or, on a machine without one, a power icon): level icons while
// discharging, charging icons while charging, 󰂅 when full. Warm below 20%,
// red below 10%; a small mark when power saver or keep awake is on.
// Click: the power popup (power/PowerPanel.qml). Hover: a summary card.

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs
import qs.power
import qs.ui

BarIcon {
    id: icon

    text: Power.icon
    color: Power.critical ? Theme.red : Power.low ? Theme.warm : Theme.foreground
    onClicked: panel.toggle()

    // power saver (leaf) or keep awake (cup), as a small mark
    Label {
        visible: Power.keepAwake || Power.profile === PowerProfile.PowerSaver
        text: Power.keepAwake ? "󰅶" : "󰌪"
        font.pixelSize: Theme.fontSize - 2
        color: Theme.accent
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: -9
        anchors.topMargin: 1
    }

    tooltipItem: Component {
        ColumnLayout {
            spacing: 8

            RowLayout {
                spacing: 12
                Label {
                    text: Power.icon
                    font.pixelSize: Theme.fontSize + 10
                    color: Power.critical ? Theme.red : Power.low ? Theme.warm : Theme.accent
                    Layout.preferredWidth: 26
                }
                ColumnLayout {
                    spacing: 1
                    Label {
                        text: Power.hasBattery ? Math.round(Power.percent) + "%" : "Power"
                        font.bold: true
                        font.pixelSize: Theme.fontSize + 1
                    }
                    Label { text: Power.stateText; opacity: 0.6 }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.surface }

            GridLayout {
                columns: 2
                columnSpacing: 10
                rowSpacing: 5

                Label { visible: Power.timeText !== ""; text: "󰔟"; color: Theme.accent }
                Label { visible: Power.timeText !== ""; text: Power.timeText }

                Label { visible: Power.hasBattery && Power.watts > 0.1; text: "󱐋"; color: Theme.accent }
                Label { visible: Power.hasBattery && Power.watts > 0.1; text: Power.watts.toFixed(1) + " W" }

                Label { text: "󰾅"; color: Theme.accent }
                Label { text: Power.profileName(Power.profile) + (Power.autoSwitched ? " (automatic)" : "") }

                Label { visible: Power.keepAwake; text: "󰅶"; color: Theme.accent }
                Label { visible: Power.keepAwake; text: "Keeping awake" }

                // apps keeping it awake (Power.awakeApps): "Steam: Playing a game"
                Label { visible: Power.awakeApps.length > 0; text: "\udb80\udd76"; color: Theme.accent }
                Label {
                    visible: Power.awakeApps.length > 0
                    text: Power.awakeApps.map(a => a.who + (a.why ? ": " + a.why : "")).join("\n")
                }

                Label { visible: Power.fullOnce; text: "󰂅"; color: Theme.accent }
                Label { visible: Power.fullOnce; text: "Charging to 100% once" }
            }
        }
    }
    showTooltip: !panel.open

    PowerPanel {
        id: panel
        anchorItem: icon
    }
}
