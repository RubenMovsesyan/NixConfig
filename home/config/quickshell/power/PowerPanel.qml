// The power popup, opened by clicking the bar's battery (or power) icon.
// The window itself, placement and closing are ui/BarPopup.qml's.
//
// Top to bottom: status, power profile, battery (graph, details, charge
// limit, what happens at 5%), keyboard light, keep awake, automatic
// profile (one on battery, one plugged in; saver when low), idle times (lock, suspend), other devices' batteries, session
// buttons. On a machine without a battery the battery parts are hidden.
// Screen things (brightness, dim, screen off, the lid) are in the display
// popup (display/DisplayPanel.qml).

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.ui

BarPopup {
    id: panel
    name: "power"

    onOpenChanged: {
        Power.viewers += open ? 1 : -1;
        confirming = "";
    }
    Component.onDestruction: if (open) Power.viewers -= 1

    // -- Small pieces used below --

    // A session button: icon over a name. With `confirm`, the first click
    // asks ("Sure?") and a second click within 4 s does it.
    property string confirming: ""
    Timer { id: confirmTimer; interval: 4000; onTriggered: panel.confirming = "" }
    component SessionButton: Rectangle {
        id: sb
        property string icon
        property string text
        property bool confirm: false
        property string note: ""            // shown instead of acting (e.g. "Later")
        signal activated()
        readonly property bool asking: panel.confirming === text
        Layout.fillWidth: true
        implicitHeight: 48
        radius: 8
        color: asking ? Theme.warm : sbMouse.containsMouse ? Theme.surface : "transparent"
        border.color: Theme.surface
        border.width: 1
        opacity: enabled ? 1 : 0.4
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 2
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: sb.icon
                font.pixelSize: Theme.fontSize + 4
                color: sb.asking ? Theme.background : Theme.accent
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: sb.asking ? "Sure?" : sb.text
                color: sb.asking ? Theme.background : Theme.foreground
                font.pixelSize: Theme.fontSize - 1
            }
        }
        MouseArea {
            id: sbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (sb.confirm && !sb.asking) {
                    panel.confirming = sb.text;
                    confirmTimer.restart();
                    return;
                }
                panel.confirming = "";
                panel.open = false;
                sb.activated();
            }
        }
    }

    // A label/value pair in the details grid.
    component Detail: RowLayout {
        property string label
        property string value
        Layout.fillWidth: true
        spacing: 6
        Label { text: parent.label; opacity: 0.6 }
        Label { text: parent.value; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
    }

    // -- Status --
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Label {
            text: Power.icon
            font.pixelSize: Theme.fontSize + 10
            color: Power.critical ? Theme.red : Power.low ? Theme.warm : Theme.accent
            Layout.preferredWidth: 26
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                font.bold: true
                text: Power.hasBattery ? `${Math.round(Power.percent)}% · ${Power.stateText}` : "Power"
            }
            Label {
                Layout.fillWidth: true
                opacity: 0.6
                text: !Power.hasBattery ? Power.stateText
                    : [Power.timeText, Power.watts > 0.1 ? Power.watts.toFixed(1) + " W" : ""].filter(s => s).join(" · ")
                    || Power.profileName(Power.profile)
            }
        }
    }

    // -- Power profile --
    Heading { text: "Power profile" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        PillButton {
            Layout.fillWidth: true
            text: "󰌪 Saver"
            highlighted: Power.profile === PowerProfile.PowerSaver
            onClicked: Power.setProfile(PowerProfile.PowerSaver)
        }
        PillButton {
            Layout.fillWidth: true
            text: "󰾅 Balanced"
            highlighted: Power.profile === PowerProfile.Balanced
            onClicked: Power.setProfile(PowerProfile.Balanced)
        }
        PillButton {
            Layout.fillWidth: true
            visible: Power.hasPerformance
            text: "󰓅 Performance"
            highlighted: Power.profile === PowerProfile.Performance
            onClicked: Power.setProfile(PowerProfile.Performance)
        }
    }
    Label {
        visible: Power.degradation !== "" || Power.autoSwitched
        Layout.fillWidth: true
        text: Power.degradation !== "" ? Power.degradation
            : "Set automatically (" + (Power.unplugged ? "on battery" : "plugged in") + "); a click here holds until plugged in or out"
        wrapMode: Text.Wrap
        font.pixelSize: Power.degradation !== "" ? Theme.fontSize : Theme.fontSize - 2
        color: Power.degradation !== "" ? Theme.warm : Theme.foreground
        opacity: Power.degradation !== "" ? 1 : 0.6
    }

    // -- Battery --
    Heading { visible: Power.hasBattery; text: "Battery" }
    BatteryGraph { visible: Power.hasBattery; Layout.fillWidth: true }
    GridLayout {
        visible: Power.hasBattery
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 16
        rowSpacing: 2
        Detail { label: "Time"; value: Power.timeText || "–" }
        Detail { label: "Draw"; value: Power.watts > 0.1 ? Power.watts.toFixed(1) + " W" : "–" }
        Detail { label: "Health"; value: Power.health > 0 ? Math.round(Power.health) + "%" : "–" }
        Detail { label: "Cycles"; value: Power.cycles >= 0 ? String(Power.cycles) : "–" }
        Detail {
            Layout.columnSpan: 2
            label: "Capacity"
            value: Power.fullWh >= 0.5 ? Power.fullWh.toFixed(1) + " Wh"
                + (Power.designWh > 0 ? ` of ${Power.designWh.toFixed(1)} Wh new` : "") : "–"
        }
    }

    // Charge limit
    RowLayout {
        visible: Power.hasBattery && Power.limitSupported
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 6
        Label { text: "Charge to"; opacity: 0.8; Layout.fillWidth: true }
        Repeater {
            model: [60, 80, 100]
            PillButton {
                required property int modelData
                text: modelData + "%"
                highlighted: !Power.fullOnce && Power.savedLimit === modelData
                onClicked: Power.setLimit(modelData)
            }
        }
    }
    RowLayout {
        visible: Power.hasBattery && Power.limitSupported && Power.savedLimit < 100
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: Power.fullOnce ? "Charging to 100% once" : "Charge to 100% once"
            opacity: 0.8
        }
        Toggle { checked: Power.fullOnce; onToggled: on => Power.setFullOnce(on) }
    }

    // At 5%: what to do (after a 30 s warning).
    Choice {
        visible: Power.hasBattery
        Layout.topMargin: 4
        popup: panel
        tiles: true
        buttonWidth: 110
        label: "At 5% battery"
        options: Power.criticalOptions
        slots: [Power.criticalAction]
        onPicked: (slot, value) => Power.settings.criticalAction = value
    }

    // -- Keyboard light --
    Heading { visible: Power.kbdLevel >= 0; text: "Keyboard light" }
    RowLayout {
        visible: Power.kbdLevel >= 0
        Layout.fillWidth: true
        spacing: 6
        Label { text: "󰌌"; color: Theme.accent; Layout.preferredWidth: 16 }
        Label { text: "Keyboard"; opacity: 0.8; Layout.fillWidth: true }
        Repeater {
            model: Power.kbdMax + 1
            PillButton {
                required property int index
                text: Power.kbdMax === 2 ? ["Off", "Low", "High"][index] : index === 0 ? "Off" : String(index)
                highlighted: Power.kbdLevel === index
                onClicked: Power.setKbd(index)
            }
        }
    }

    // -- Keep awake --
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        Label { text: "󰅶"; color: Power.keepAwake ? Theme.accent : Theme.foreground; Layout.preferredWidth: 16 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Keep awake" }
            Label { text: "No dimming, screen off or suspend"; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
        }
        Toggle { checked: Power.keepAwake; onToggled: on => Power.keepAwake = on }
    }

    // -- Automatic profile (laptops) --
    Heading { visible: Power.hasBattery; text: "Automatic profile" }
    IdleHeader { visible: Power.hasBattery; buttonWidth: 110 }
    Choice {
        visible: Power.hasBattery
        popup: panel
        label: "Profile"
        buttonWidth: 110
        options: Power.autoOptions
        // Without a Performance profile it means Balanced: show that.
        slots: [Power.settings.profileBattery, Power.settings.profileAc]
            .map(v => v === "performance" && !Power.hasPerformance ? "balanced" : v)
        onPicked: (slot, value) => {
            if (slot === 0) Power.settings.profileBattery = value;
            else Power.settings.profileAc = value;
        }
    }
    RowLayout {
        visible: Power.hasBattery
        Layout.fillWidth: true
        Label { text: "Power saver when low"; opacity: 0.8; Layout.fillWidth: true }
        Toggle { checked: Power.settings.saverBelow; onToggled: on => Power.settings.saverBelow = on }
    }
    Choice {
        visible: Power.hasBattery && Power.settings.saverBelow
        popup: panel
        label: "Low means below"
        options: [10, 15, 20, 30, 40, 50].map(p => ({ value: p, text: p + "%" }))
        slots: [Power.settings.saverPercent]
        onPicked: (slot, value) => Power.settings.saverPercent = value
    }
    Label {
        visible: Power.hasBattery
        Layout.fillWidth: true
        text: "Applied when plugged in or out; low battery wins over the battery choice."
        wrapMode: Text.Wrap
        opacity: 0.5
        font.pixelSize: Theme.fontSize - 2
    }

    // -- Idle times (dim and screen off: in the display popup) --
    Heading { text: "When idle" }
    IdleHeader {}
    Choice {
        popup: panel
        label: "Lock"
        options: Power.idleOptions
        slots: Power.idleSlots("lock")
        onPicked: (slot, value) => Power.setIdleSlot("lock", slot, value)
    }
    Choice {
        popup: panel
        label: "Suspend"
        options: Power.idleOptions
        slots: Power.idleSlots("suspend")
        onPicked: (slot, value) => Power.setIdleSlot("suspend", slot, value)
    }

    // -- Other devices' batteries --
    Heading { visible: Power.otherDevices.length > 0; text: "Devices" }
    Repeater {
        model: ScriptModel { values: Power.otherDevices }
        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            Label { text: Power.deviceIcon(modelData); color: Theme.accent; Layout.preferredWidth: 16 }
            Label { text: Power.deviceName(modelData); Layout.fillWidth: true }
            Label {
                text: Power.devicePercent(modelData) + "%"
                color: Power.devicePercent(modelData) <= 15 ? Theme.warm : Theme.foreground
            }
        }
    }

    // -- Session --
    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: 8
        columns: 3
        columnSpacing: 6
        rowSpacing: 6
        SessionButton { icon: "󰌾"; text: "Lock"; onActivated: Power.lock() }
        SessionButton { icon: "󰒲"; text: "Suspend"; onActivated: Power.suspend() }
        SessionButton { icon: "󰋊"; text: "Hibernate"; visible: Power.canHibernate; confirm: true; onActivated: Power.hibernate() }
        SessionButton { icon: "󰍃"; text: "Log out"; confirm: true; onActivated: Power.logout() }
        SessionButton { icon: "󰜉"; text: "Restart"; confirm: true; onActivated: Power.reboot() }
        SessionButton { icon: "󰐥"; text: "Shut down"; confirm: true; onActivated: Power.poweroff() }
    }
}
