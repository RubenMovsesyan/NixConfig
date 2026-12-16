// Day and time ("Tuesday 07:42 PM"). Click to switch to the date
// ("15 December W51 2026") and back, like waybar's clock.

import QtQuick
import Quickshell
import qs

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
}
