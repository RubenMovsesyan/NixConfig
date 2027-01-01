// The display popup, opened by clicking the bar's screen icon (right of the
// battery). Top to bottom: which screens are on (and the "Display
// settings" button: resolution, scale, arrangement in their own popup,
// DisplaySettings.qml), brightness, night light, keep awake (Power.keepAwake;
// saved, so it stays on across logins), the screen's idle times (dim, screen off),
// and what closing the lid does (with a monitor plugged in, and without
// one). The window itself is ui/BarPopup.qml's.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui
import qs.power

BarPopup {
    id: panel
    name: "display"

    onOpenChanged: Display.viewers += open ? 1 : -1
    Component.onDestruction: if (open) Display.viewers -= 1

    // -- Status --
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Label { text: "󰍹"; font.pixelSize: Theme.fontSize + 10; color: Theme.accent; Layout.preferredWidth: 26 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { Layout.fillWidth: true; font.bold: true; text: "Display" }
            Label {
                Layout.fillWidth: true
                opacity: 0.6
                text: {
                    const n = Display.externals.length;
                    const ext = n === 0 ? "" : n === 1 ? "1 monitor" : n + " monitors";
                    if (!Display.internalName) return ext || "No screens";
                    const laptop = Display.laptopScreenOff ? "laptop screen off" : "laptop screen";
                    return ext ? `${ext} + ${laptop}` : "Laptop screen";
                }
            }
        }
        PillButton {
            text: "Display settings…"
            onClicked: { panel.close(); Monitors.open = true; }
        }
    }

    // -- Brightness (the laptop screen) --
    Heading { visible: Power.brightness >= 0; text: "Brightness" }
    RowLayout {
        visible: Power.brightness >= 0
        Layout.fillWidth: true
        spacing: 8
        Label { text: "󰃠"; color: Theme.accent; Layout.preferredWidth: 16 }
        Slider {
            Layout.fillWidth: true
            value: Math.max(0, Power.brightness)
            // never all the way to 0: a black screen is hard to undo
            onMoved: v => Power.setBrightness(Math.max(1, Math.round(v * 100)) + "%", false)
        }
        Label { text: Math.round(Power.brightness * 100) + "%"; opacity: 0.7; Layout.preferredWidth: 36 }
    }

    // -- Night light --
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        Label { text: "󰖔"; color: Display.nightLight ? Theme.accent : Theme.foreground; Layout.preferredWidth: 16 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Night light" }
            Label { text: "Warmer colours (Super+Ctrl+N)"; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
        }
        Toggle { checked: Display.nightLight; onToggled: Display.toggleNightLight() }
    }

    // -- Keep awake (Power.keepAwake, saved in power.json) --
    RowLayout {
        Layout.fillWidth: true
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

    // -- Idle times for the screen --
    Heading { text: "When idle" }
    IdleHeader {}
    Choice {
        visible: Power.brightness >= 0
        popup: panel
        label: "Dim screen"
        options: Power.idleOptions
        slots: Power.idleSlots("dim")
        onPicked: (slot, value) => Power.setIdleSlot("dim", slot, value)
    }
    Choice {
        popup: panel
        label: "Screen off"
        options: Power.idleOptions
        slots: Power.idleSlots("screenOff")
        onPicked: (slot, value) => Power.setIdleSlot("screenOff", slot, value)
    }
    Label {
        Layout.fillWidth: true
        text: "Lock and suspend: in the power popup."
        opacity: 0.5
        font.pixelSize: Theme.fontSize - 2
    }

    // -- Lid --
    Heading { visible: Display.hasLid; text: "When the lid closes" }
    Choice {
        visible: Display.hasLid
        popup: panel
        tiles: true
        buttonWidth: 150
        label: "Monitor plugged in"
        options: Display.dockedOptions
        slots: [Display.settings.lidDocked]
        onPicked: (slot, value) => Display.settings.lidDocked = value
    }
    Choice {
        visible: Display.hasLid
        popup: panel
        tiles: true
        buttonWidth: 150
        label: Power.hasBattery ? "No monitor, on battery" : "No monitor"
        options: Display.lidOptions
        slots: [Display.usable(Display.settings.lidBattery)]
        onPicked: (slot, value) => Display.settings.lidBattery = value
    }
    Choice {
        visible: Display.hasLid && Power.hasBattery
        popup: panel
        tiles: true
        buttonWidth: 150
        label: "No monitor, plugged in"
        options: Display.lidOptions
        slots: [Display.usable(Display.settings.lidAc)]
        onPicked: (slot, value) => Display.settings.lidAc = value
    }
    Label {
        visible: Display.hasLid && !Power.canHibernate
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Hibernate isn't available yet (it needs a restart after it was set up)."
        opacity: 0.5
        font.pixelSize: Theme.fontSize - 2
    }
}
