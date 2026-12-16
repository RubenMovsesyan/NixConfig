// One app playing sound, in the audio popup's "Apps" box: name, mute,
// volume; the chevron opens a list of outputs to move it to.

import QtQuick
import QtQuick.Layouts
import qs
import qs.ui

ColumnLayout {
    id: row

    required property var modelData
    required property int index
    readonly property var stream: modelData
    readonly property var target: Audio.streamTarget(stream)
    property bool expanded: false

    spacing: 4
    width: ListView.view ? ListView.view.width : implicitWidth

    onExpandedChanged: if (expanded)
        Qt.callLater(() => row.ListView.view?.positionViewAtIndex(row.index, ListView.Contain))

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: 8

        // mute
        Label {
            text: Audio.muted(row.stream) ? "󰝟" : "󰕾"
            color: Audio.muted(row.stream) ? Theme.warm : Theme.accent
            Layout.preferredWidth: 14
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.toggleMute(row.stream)
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Label { text: Audio.appName(row.stream); Layout.fillWidth: true }
                Label {
                    // where it plays, when that's not the default output
                    visible: row.target !== null && row.target !== Audio.sink
                    text: "→ " + Audio.deviceName(row.target)
                    opacity: 0.6
                    Layout.maximumWidth: 120
                }
                Label { text: Audio.percent(row.stream) + "%"; opacity: 0.7 }
            }
            Slider {
                Layout.fillWidth: true
                value: Audio.volume(row.stream)
                to: Audio.maxVolume
                mark: 1
                onMoved: v => Audio.setVolume(row.stream, v)
            }
        }
        // move to another output
        Label {
            visible: Audio.sinks.length > 1
            text: row.expanded ? "󰅃" : "󰅀"
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: row.expanded = !row.expanded
            }
        }
    }

    ColumnLayout {
        visible: row.expanded
        Layout.fillWidth: true
        Layout.leftMargin: 28
        Layout.bottomMargin: 4
        spacing: 2
        Label { text: "Play on:"; opacity: 0.6 }
        Repeater {
            model: Audio.sinks
            delegate: Item {
                id: choice
                required property var modelData
                readonly property bool current: row.target === modelData
                Layout.fillWidth: true
                implicitHeight: choiceRow.implicitHeight + 4
                RowLayout {
                    id: choiceRow
                    anchors.fill: parent
                    spacing: 6
                    Label { text: Audio.sinkIcon(choice.modelData); color: choice.current ? Theme.accent : Theme.foreground; Layout.preferredWidth: 14 }
                    Label {
                        text: Audio.deviceName(choice.modelData)
                        color: choice.current ? Theme.accent : Theme.foreground
                        Layout.fillWidth: true
                    }
                    Label { visible: choice.current; text: "󰄬"; color: Theme.accent }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Audio.moveStream(row.stream, choice.modelData); row.expanded = false; }
                }
            }
        }
    }
}
