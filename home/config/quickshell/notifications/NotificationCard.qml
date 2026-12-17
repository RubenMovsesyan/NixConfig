// One notification as a card: app, time, title, text, picture, progress
// bar, buttons. Used by the popups and by the history panel (`inPanel`:
// smaller, with pin / snooze / clear). Clicking the card does the app's
// default action or brings up its window (Notifs.activate).

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui

Rectangle {
    id: card

    required property var entry
    property bool inPanel: false
    property int stacked: 0          // popups: how many more are behind it
    property int digestCount: 0      // a digest card: how many came in

    // The live notification, while the app still has it (buttons, reply).
    readonly property var n: { Notifs.liveRevision; return Notifs.live[entry.key] ?? null; }
    readonly property var buttons: n ? n.actions.filter(a => a.identifier !== "default" && a.text) : []
    // A picture (not an icon name sent as one, see Notifs.snapshot).
    readonly property string image: n && n.image && !n.image.startsWith("image://icon/") ? n.image : entry.imagePath
    property bool replying: false
    property bool snoozing: false

    implicitHeight: content.implicitHeight + 20
    radius: 8
    color: Theme.background
    border.width: 1
    border.color: entry.urgency === 2 ? Theme.warm : Theme.surface

    // Clicks on the card itself (the buttons sit on top of it).
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.activate(card.entry.key)
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 4

        // App, time, controls.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Image {
                readonly property string src: Notifs.iconSource(card.entry.appIcon)
                visible: src !== "" && status !== Image.Error
                source: src
                sourceSize: Qt.size(16, 16)
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
            }
            Label {
                text: card.entry.app + (card.digestCount > 0 ? " · " + card.digestCount + " new" : "")
                opacity: 0.6
                Layout.fillWidth: true
            }
            Label { visible: !card.entry.read && card.inPanel; text: "●"; color: Theme.accent; font.pixelSize: Theme.fontSize - 4 }
            Label { text: Notifs.timeText(card.entry.time); opacity: 0.5 }
            Label {
                visible: card.inPanel
                text: "󰐃"
                color: card.entry.pinned ? Theme.accent : Theme.foreground
                opacity: card.entry.pinned ? 1 : 0.5
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.togglePin(card.entry.key) }
            }
            Label {
                visible: card.inPanel
                text: "󰒲"
                opacity: card.snoozing ? 1 : 0.5
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.snoozing = !card.snoozing }
            }
            Label {
                text: "󰅖"
                opacity: 0.6
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.inPanel ? Notifs.removeEntry(card.entry.key, true) : Notifs.dismissPopup(card.entry.key)
                }
            }
        }

        // Title and text, with the picture on the right.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: card.entry.summary
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Label {
                    Layout.fillWidth: true
                    visible: card.entry.body !== ""
                    text: card.entry.body
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: card.inPanel ? 3 : 5
                    opacity: 0.85
                    linkColor: Theme.accent
                    onLinkActivated: link => Notifs.openLink(card.entry.key, link)
                }
            }
            Image {
                visible: card.image !== "" && status === Image.Ready
                source: card.image
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectCrop
                Layout.preferredWidth: card.inPanel ? 36 : 48
                Layout.preferredHeight: card.inPanel ? 36 : 48
                Layout.alignment: Qt.AlignTop
            }
        }

        // Progress (a download, a copy, ...).
        Rectangle {
            visible: card.entry.progress >= 0
            Layout.fillWidth: true
            Layout.topMargin: 2
            implicitHeight: 4
            radius: 2
            color: Theme.surface
            Rectangle {
                width: parent.width * card.entry.progress / 100
                height: parent.height
                radius: 2
                color: Theme.accent
            }
        }

        // Buttons: the app's own, then ours (copy a code, open a link, reply).
        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 6
            visible: card.buttons.length > 0 || card.entry.code !== "" || card.entry.link !== "" || (card.n?.hasInlineReply ?? false)
            Repeater {
                model: card.buttons
                PillButton {
                    required property var modelData
                    text: modelData.text
                    onClicked: Notifs.invokeAction(card.entry.key, modelData.identifier)
                }
            }
            PillButton {
                visible: card.entry.code !== ""
                text: "󰆏 Copy " + card.entry.code
                highlighted: true
                onClicked: Notifs.copyCode(card.entry.key, card.entry.code)
            }
            PillButton {
                visible: card.entry.link !== ""
                text: "󰏌 Open link"
                onClicked: Notifs.openLink(card.entry.key, card.entry.link)
            }
            PillButton {
                visible: (card.n?.hasInlineReply ?? false) && !card.replying
                text: "󰑚 Reply"
                onClicked: { card.replying = true; replyField.focusInput(); }
            }
        }

        // Reply box.
        RowLayout {
            visible: card.replying
            Layout.fillWidth: true
            spacing: 6
            Field {
                id: replyField
                Layout.fillWidth: true
                placeholder: card.n?.inlineReplyPlaceholder || "Reply…"
                onAccepted: { Notifs.reply(card.entry.key, text); card.replying = false; text = ""; }
            }
            PillButton {
                text: "Send"
                highlighted: true
                onClicked: replyField.accepted()
            }
        }

        // Snooze choices (panel).
        RowLayout {
            visible: card.snoozing
            spacing: 6
            Label { text: "Remind me in"; opacity: 0.7 }
            Repeater {
                model: [{ t: "15 min", ms: 15 * 60000 }, { t: "1 h", ms: 3600000 }, { t: "3 h", ms: 3 * 3600000 }, { t: "Tomorrow", ms: -1 }]
                PillButton {
                    required property var modelData
                    text: modelData.t
                    onClicked: {
                        Notifs.snooze(card.entry.key, modelData.ms < 0 ? Notifs.tomorrowMorning() : Date.now() + modelData.ms);
                        card.snoozing = false;
                    }
                }
            }
        }

        // Popups: more of this app's notifications behind this one.
        Label {
            visible: card.stacked > 0
            text: "+" + card.stacked + " more"
            opacity: 0.5
        }
    }
}
