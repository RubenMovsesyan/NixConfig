// The bell's panel: do-not-disturb, then the history grouped by app
// (search, filters, pin / snooze / clear), then each app's rule.
// Closing it marks everything read.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui

BarPopup {
    id: panel
    name: "notifications"
    implicitWidth: 420

    property string search: ""
    property string filter: "all"        // all, unread, today, pinned
    property string ruleApp: ""          // the app whose rule row is open
    property string confirming: ""       // "all" or an app, asking "Sure?"
    Timer { id: confirmTimer; interval: 4000; onTriggered: panel.confirming = "" }
    function confirm(what, action) {
        if (confirming === what) { confirming = ""; action(); }
        else { confirming = what; confirmTimer.restart(); }
    }

    onOpenChanged: {
        Notifs.viewers += open ? 1 : -1;
        if (open) Notifs.dismissAllPopups();    // they're all in the list
        else { Notifs.markAllRead(); ruleApp = ""; }
    }
    Component.onDestruction: if (open) Notifs.viewers -= 1

    function matches(e) {
        if (e.transient || e.snoozedUntil) return false;
        if (filter === "unread" && e.read) return false;
        if (filter === "pinned" && !e.pinned) return false;
        if (filter === "today" && new Date(e.time).toDateString() !== new Date().toDateString()) return false;
        if (search === "") return true;
        const q = search.toLowerCase();
        return (e.app + " " + e.summary + " " + Notifs.plainText(e.body)).toLowerCase().includes(q);
    }
    // [{ app, items }], newest app first; pinned ones first within an app.
    readonly property var groups: {
        const order = [], by = {};
        for (const e of Notifs.entries) {
            if (!matches(e)) continue;
            if (!by[e.app]) { by[e.app] = []; order.push(e.app); }
            by[e.app].push(e);
        }
        return order.map(a => ({ app: a, items: by[a].filter(e => e.pinned).concat(by[a].filter(e => !e.pinned)) }));
    }
    readonly property var snoozed: Notifs.entries.filter(e => e.snoozedUntil)

    // ---- Header: do not disturb ----
    RowLayout {
        Layout.fillWidth: true
        Label { text: "Notifications"; font.bold: true; Layout.fillWidth: true }
        Label { text: "Do not disturb"; opacity: 0.7 }
        Toggle { checked: Notifs.settings.dnd; onToggled: on => Notifs.setDnd(on) }
    }
    Label {
        visible: Notifs.dndActive && !Notifs.settings.dnd
        text: "󰂛 Quiet now: " + Notifs.dndReason
        color: Theme.warm
    }
    Expander { id: auto; title: "Quiet automatically…" }
    GridLayout {
        visible: auto.expanded
        Layout.fillWidth: true
        Layout.leftMargin: 14
        columns: 2
        rowSpacing: 4
        Label { text: "While something is fullscreen"; Layout.fillWidth: true }
        Toggle { checked: Notifs.settings.dndFullscreen; onToggled: on => Notifs.settings.dndFullscreen = on }
        Label { text: "While sharing the screen"; Layout.fillWidth: true }
        Toggle { checked: Notifs.settings.dndScreenShare; onToggled: on => Notifs.settings.dndScreenShare = on }
        Label { text: "Every day, from … to …"; Layout.fillWidth: true }
        Toggle { checked: Notifs.settings.dndSchedule; onToggled: on => Notifs.settings.dndSchedule = on }
        RowLayout {
            Layout.columnSpan: 2
            visible: Notifs.settings.dndSchedule
            spacing: 6
            Repeater {
                // Click: 30 minutes later, right-click: earlier, or scroll.
                model: [{ k: "dndFrom", t: "From" }, { k: "dndTo", t: "to" }]
                RowLayout {
                    required property var modelData
                    spacing: 4
                    Label { text: modelData.t; opacity: 0.7 }
                    PillButton {
                        text: Notifs.minutesText(Notifs.settings[modelData.k])
                        function step(d) { Notifs.settings[modelData.k] = (Notifs.settings[modelData.k] + d * 30 + 1440) % 1440; }
                        onClicked: step(1)
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: parent.step(-1)
                            onWheel: w => parent.step(w.angleDelta.y > 0 ? 1 : -1)
                        }
                    }
                }
            }
        }
    }

    // ---- Search and filters ----
    Field {
        Layout.fillWidth: true
        Layout.topMargin: 4
        placeholder: "Search notifications"
        onTextChanged: panel.search = text
    }
    RowLayout {
        spacing: 6
        Repeater {
            model: [{ k: "all", t: "All" }, { k: "unread", t: "Unread" }, { k: "today", t: "Today" }, { k: "pinned", t: "Pinned" }]
            PillButton {
                required property var modelData
                text: modelData.t + (modelData.k === "unread" && Notifs.unread ? " " + Notifs.unread : "")
                highlighted: panel.filter === modelData.k
                onClicked: panel.filter = modelData.k
            }
        }
    }

    // ---- The history ----
    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(440, Math.max(60, inner.implicitHeight))
        contentHeight: inner.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: inner
            width: parent.width
            spacing: 6

            Label {
                visible: panel.groups.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 16
                horizontalAlignment: Text.AlignHCenter
                text: panel.search || panel.filter !== "all" ? "Nothing matches" : "No notifications"
                opacity: 0.6
            }

            Repeater {
                model: panel.groups
                ColumnLayout {
                    id: group
                    required property var modelData
                    readonly property var rule: Notifs.ruleFor(modelData.app)
                    Layout.fillWidth: true
                    spacing: 4

                    // App header: name, count, its rule, menu, clear.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 6
                        Label { text: group.modelData.app; font.bold: true }
                        Label { text: group.modelData.items.length; opacity: 0.5 }
                        Label {
                            visible: group.rule.mode !== "show" || group.rule.important
                            text: (group.rule.mode !== "show" ? Notifs.modeNames[group.rule.mode] : "") + (group.rule.important ? " ★" : "")
                            color: Theme.accent
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: "󰒓"
                            opacity: panel.ruleApp === group.modelData.app ? 1 : 0.5
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.ruleApp = panel.ruleApp === group.modelData.app ? "" : group.modelData.app
                            }
                        }
                        PillButton {
                            text: panel.confirming === group.modelData.app ? "Sure?" : "Clear"
                            highlighted: panel.confirming === group.modelData.app
                            onClicked: panel.confirm(group.modelData.app, () => Notifs.clearApp(group.modelData.app))
                        }
                    }
                    RuleRow { visible: panel.ruleApp === group.modelData.app; app: group.modelData.app }

                    Repeater {
                        model: group.modelData.items.slice(0, 50)
                        NotificationCard {
                            required property var modelData
                            Layout.fillWidth: true
                            entry: modelData
                            inPanel: true
                        }
                    }
                }
            }
        }
    }

    // ---- Snoozed ----
    Expander {
        id: snoozedList
        visible: panel.snoozed.length > 0
        title: "Snoozed (" + panel.snoozed.length + ")"
    }
    Repeater {
        model: snoozedList.expanded ? panel.snoozed : []
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Label { text: modelData.app + ": " + modelData.summary; Layout.fillWidth: true }
            Label { text: Qt.formatDateTime(new Date(modelData.snoozedUntil), "ddd hh:mm"); opacity: 0.6 }
            PillButton { text: "Now"; onClicked: Notifs.unsnooze(modelData.key) }
        }
    }

    // ---- App rules (also for muted apps, which never show up above) ----
    Expander {
        id: rulesList
        visible: Object.keys(Notifs.rules).length > 0
        title: "App rules (" + Object.keys(Notifs.rules).length + ")"
    }
    Repeater {
        model: rulesList.expanded ? Object.keys(Notifs.rules).sort() : []
        ColumnLayout {
            required property string modelData
            Layout.fillWidth: true
            Layout.leftMargin: 14
            spacing: 2
            Label { text: modelData; font.bold: true }
            RuleRow { app: modelData }
        }
    }

    // ---- Footer ----
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Label {
            text: Notifs.entries.filter(e => !e.transient).length + " kept · " + Notifs.settings.keepDays + " days"
            opacity: 0.5
            Layout.fillWidth: true
        }
        PillButton {
            visible: Notifs.entries.length > 0
            text: panel.confirming === "all" ? "Sure? Clear all" : "Clear all"
            highlighted: panel.confirming === "all"
            onClicked: panel.confirm("all", () => Notifs.clearAll())
        }
    }

    // An app's rule: what its notifications do, and whether they get
    // through do-not-disturb.
    component RuleRow: RowLayout {
        id: row
        property string app
        readonly property var rule: Notifs.ruleFor(app)
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: ["show", "digest", "quiet", "mute"]
            PillButton {
                required property string modelData
                text: Notifs.modeNames[modelData]
                highlighted: row.rule.mode === modelData
                onClicked: Notifs.setRule(row.app, { mode: modelData })
            }
        }
        Item { Layout.fillWidth: true }
        Label { text: "Important"; opacity: 0.7 }
        Toggle { checked: row.rule.important; onToggled: on => Notifs.setRule(row.app, { important: on }) }
    }
}
