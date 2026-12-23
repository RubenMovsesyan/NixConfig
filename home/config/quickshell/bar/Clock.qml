// Day and time ("Tuesday 07:42 PM"). Click to switch to the date
// ("15 December W51 2026") and back, like waybar's clock.
//
// Right of it: the config update icon while there is one (UpdateIcon.qml).
//
// Our own short messages (status/Status.qml: "Connected to TestNet") slide
// out from under it to the right, stay a moment and slide back, on the bar
// of the screen in use.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.status

Text {
    id: clock

    property bool showDate: false

    // ISO week number (01-53), what waybar's %V shows.
    function isoWeek(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        d.setUTCDate(d.getUTCDate() + 4 - (d.getUTCDay() || 7));   // Thursday of this week
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        const week = Math.ceil(((d - yearStart) / 86400000 + 1) / 7);
        return String(week).padStart(2, "0");
    }

    // SystemClock updates `date` every minute; the text below follows.
    SystemClock {
        id: time
        precision: SystemClock.Minutes
    }

    text: showDate
        ? Qt.formatDateTime(time.date, "dd MMMM") + " W" + isoWeek(time.date) + Qt.formatDateTime(time.date, " yyyy")
        : Qt.formatDateTime(time.date, "dddd hh:mm AP")   // AP: 12-hour clock with AM/PM

    color: Theme.foreground
    font.family: Theme.font
    font.pixelSize: Theme.fontSize

    MouseArea {
        anchors.fill: parent
        onClicked: clock.showDate = !clock.showDate
    }

    // ---- Recording: a red dot and the time, left of the clock ----
    RecordIndicator {
        anchors.right: parent.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
    }

    // ---- Config update: an icon right of the clock, while there's one ----
    UpdateIcon {
        id: updateIcon
        x: clock.width + 10
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
    }

    // ---- The status pill ----
    property var screen: null
    readonly property bool here: screen?.name === (Hyprland.focusedMonitor?.name ?? screen?.name)

    // A clipped strip starting at the clock's right edge: the pill moves in
    // from its left side, so it seems to come out from under the clock.
    Item {
        // (after the update icon when it shows)
        x: clock.width + 6 + (updateIcon.visible ? updateIcon.width + 10 : 0)
        anchors.verticalCenter: parent.verticalCenter
        width: pill.width + 4
        height: pill.height
        clip: true
        visible: clock.here && Status.current !== null

        Rectangle {
            id: pill
            x: Status.shown ? 0 : -width - 8
            Behavior on x { NumberAnimation { duration: Theme.slidePill; easing.type: Theme.slideEasing } }
            opacity: Status.shown ? 1 : 0.3
            Behavior on opacity { NumberAnimation { duration: 320 } }
            width: row.implicitWidth + 20
            height: 20
            radius: 10
            color: Theme.surface
            border.color: Status.current?.warn ? Theme.warm : Theme.surface
            border.width: 1

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 6
                // A colour (from the colour picker): a dot of it.
                Rectangle {
                    visible: (Status.current?.swatch ?? "") !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 12
                    radius: 6
                    color: Status.current?.swatch || "transparent"
                    border.color: Theme.foreground
                    border.width: 1
                }
                Text {
                    visible: text !== ""
                    text: Status.current?.icon ?? ""
                    color: Status.current?.warn ? Theme.warm : Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
                Text {
                    // Long ones end in "…" rather than run over the bar's icons.
                    // (a bit shorter with a button)
                    width: Math.min(implicitWidth, Status.current?.label ? 280 : 340)
                    elide: Text.ElideRight
                    text: Status.current?.text ?? ""
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
                // The button (Open, Join, ...): the whole pill is clickable.
                Rectangle {
                    visible: (Status.current?.label ?? "") !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: buttonText.implicitWidth + 14
                    height: 16
                    radius: 8
                    color: Theme.accent
                    Text {
                        id: buttonText
                        anchors.centerIn: parent
                        text: Status.current?.label ?? ""
                        color: Theme.background
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: (Status.current?.command ?? "") !== ""
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: Status.hovered = containsMouse
                onClicked: Status.activate()
            }
        }
    }
}
