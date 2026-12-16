// Battery, like waybar's: level icons while discharging, charging icons
// while charging, 󰂅 when full, hidden when plugged in but not charging and
// on machines without a battery. (Data from UPower.)

import QtQuick
import Quickshell.Services.UPower

BarIcon {
    readonly property UPowerDevice battery: UPower.displayDevice
    // percentage: 0..1 (or 0..100 on some versions): make it 0..100
    readonly property real percent: !battery ? 0
        : battery.percentage > 1 ? battery.percentage : battery.percentage * 100
    readonly property int chargeState: battery?.state ?? UPowerDeviceState.Unknown

    readonly property var levelIcons: ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    readonly property var chargingIcons: ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]

    function pick(icons) {
        return icons[Math.min(icons.length - 1, Math.floor(percent / (100 / icons.length)))];
    }

    visible: (battery?.isLaptopBattery ?? false) && text !== ""
    text: chargeState === UPowerDeviceState.Charging ? pick(chargingIcons)
        : chargeState === UPowerDeviceState.Discharging ? pick(levelIcons)
        : chargeState === UPowerDeviceState.FullyCharged ? "󰂅"
        : chargeState === UPowerDeviceState.PendingCharge ? ""          // plugged, not charging
        : Math.round(percent) + "% " + pick(levelIcons)
}
