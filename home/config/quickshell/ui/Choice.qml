// A setting picked from a list (a dropdown that opens in place): a label,
// then a button per "slot" showing its current choice. Clicking a button
// opens the choices below the row; clicking one picks it and closes.
// Most settings have one slot; the idle times have two (on battery,
// plugged in), so one row can hold both. tiles: true shows the choices as
// big icon tiles (like the power popup's Lock / Suspend buttons).

import QtQuick
import QtQuick.Layouts
import qs

// Example:
//   Choice {
//       popup: panel                     // only one Choice open per popup
//       label: "Dim screen"
//       options: [{ value: 0, text: "Never" }, { value: 60, text: "1 min" }]
//       slots: [Power.idle("dim", true), Power.idle("dim", false)]
//       onPicked: (slot, value) => ...
//   }
// With tiles, each option also has an `icon`.

ColumnLayout {
    id: choice

    required property var popup         // a BarPopup: holds which Choice is open
    property string label
    property string note: ""            // a smaller line under the label
    property var options: []            // [{ value, text, icon? }]
    property var slots: []              // the current value of each slot
    property bool tiles: false
    property int buttonWidth: 96
    signal picked(int slot, var value)

    // Which slot is open: -1 = closed.
    readonly property int openSlot: popup.openChoice === choice ? popup.openSlot : -1
    function optionFor(v) { return options.find(o => o.value === v) ?? { text: String(v), icon: "" }; }

    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { Layout.fillWidth: true; text: choice.label; opacity: 0.8 }
            Label {
                Layout.fillWidth: true
                visible: choice.note !== ""
                text: choice.note
                opacity: 0.5
                font.pixelSize: Theme.fontSize - 2
            }
        }
        Repeater {
            model: choice.slots
            // The button: current choice and an arrow.
            Rectangle {
                id: button
                required property var modelData
                required property int index
                readonly property bool isOpen: choice.openSlot === index
                Layout.preferredWidth: choice.buttonWidth
                implicitHeight: 22
                radius: 11
                color: isOpen ? Theme.accent : buttonMouse.containsMouse ? Theme.surface : "transparent"
                border.color: isOpen ? Theme.accent : Theme.surface
                border.width: 1
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 7
                    spacing: 4
                    Label {
                        Layout.fillWidth: true
                        text: choice.optionFor(button.modelData).text
                        color: button.isOpen ? Theme.background : Theme.foreground
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Label {
                        text: button.isOpen ? "󰅃" : "󰅀"
                        color: button.isOpen ? Theme.background : Theme.foreground
                        opacity: 0.7
                    }
                }
                MouseArea {
                    id: buttonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (button.isOpen) { choice.popup.openChoice = null; return; }
                        choice.popup.openChoice = choice;
                        choice.popup.openSlot = button.index;
                    }
                }
            }
        }
    }

    // The choices, under the row.
    GridLayout {
        visible: choice.openSlot >= 0
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        columns: choice.tiles ? 3 : 5
        columnSpacing: 6
        rowSpacing: 6

        Repeater {
            model: choice.openSlot >= 0 ? choice.options : []
            Rectangle {
                id: option
                required property var modelData
                readonly property bool selected: modelData.value === choice.slots[choice.openSlot]
                Layout.fillWidth: true
                implicitHeight: choice.tiles ? 48 : 22
                radius: choice.tiles ? 8 : 11
                color: selected ? Theme.accent : optionMouse.containsMouse ? Theme.surface : "transparent"
                border.color: selected ? Theme.accent : Theme.surface
                border.width: 1

                // Tiles: icon over name. Pills: just the name.
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    spacing: 2
                    Label {
                        visible: choice.tiles
                        Layout.alignment: Qt.AlignHCenter
                        text: option.modelData.icon ?? ""
                        font.pixelSize: Theme.fontSize + 4
                        color: option.selected ? Theme.background : Theme.accent
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: option.modelData.text
                        color: option.selected ? Theme.background : Theme.foreground
                        font.pixelSize: choice.tiles ? Theme.fontSize - 1 : Theme.fontSize
                    }
                }
                MouseArea {
                    id: optionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        // Pick first, close last: closing removes this
                        // button, and the rest of this code with it.
                        const popup = choice.popup;
                        choice.picked(choice.openSlot, option.modelData.value);
                        popup.openChoice = null;
                    }
                }
            }
        }
    }
}
