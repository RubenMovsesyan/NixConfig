// One Wi-Fi network in the popup's list.
//
// Click a saved or open network to join it. A new secured network opens a
// password box instead (Enter joins). The chevron on the right shows the
// actions: disconnect, forget. A failed attempt shows why, under the name.

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import qs
import qs.ui

ColumnLayout {
    id: row

    required property var modelData
    // While a row is being removed its network may already be gone (it then
    // reads as null), and bindings can still run: so every read below has a
    // default, e.g. (network?.connected ?? false), instead of throwing.
    readonly property var network: modelData
    property bool expanded: false

    readonly property string failure: Net.failures[(network?.name ?? "")] ?? ""
    readonly property bool secured: Net.secured(network)
    readonly property bool enterprise: Net.enterprise(network)
    // Ask for a password: secured, not saved (or the saved one failed).
    readonly property bool needsPassword: secured && !enterprise && (!(network?.known ?? false) || failure !== "")
    readonly property bool connecting: (network?.state ?? -1) === ConnectionState.Connecting

    spacing: 4
    width: ListView.view ? ListView.view.width : implicitWidth

    // A failure opens the row, so the password box and the reason show.
    onFailureChanged: if (failure !== "") expanded = true

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 26
        radius: 4
        color: mouse.containsMouse ? Theme.surface : "transparent"

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if ((row.network?.connected ?? false) || row.needsPassword || (row.enterprise && !(row.network?.known ?? false)))
                    row.expanded = !row.expanded;
                else
                    Net.join(row.network);
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 8

            Label {
                text: Net.signalIcon(row.network)
                color: (row.network?.connected ?? false) ? Theme.accent : Theme.foreground
            }
            Label {
                Layout.fillWidth: true
                text: (row.network?.name ?? "")
                color: (row.network?.connected ?? false) ? Theme.accent : Theme.foreground
                font.bold: (row.network?.connected ?? false)
            }
            Label {
                visible: row.connecting || (row.network?.stateChanging ?? false)
                text: row.connecting ? "connecting…" : "…"
                opacity: 0.7
                SequentialAnimation on opacity {
                    running: row.connecting
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 500 }
                    NumberAnimation { to: 0.9; duration: 500 }
                }
            }
            Label { visible: (row.network?.known ?? false); text: "󰆓"; opacity: 0.6 }   // saved
            Label { visible: row.secured; text: "󰌾"; opacity: 0.6 }          // password
            Label {
                // Actions for saved/connected networks
                visible: (row.network?.known ?? false) || (row.network?.connected ?? false)
                text: row.expanded ? "󰅃" : "󰅀"
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.expanded = !row.expanded
                }
            }
        }
    }

    // What failed (e.g. wrong password)
    Label {
        visible: row.failure !== ""
        Layout.leftMargin: 28
        text: "󰀦 " + row.failure
        color: Theme.warm
    }

    // Opened: password box and/or actions
    ColumnLayout {
        visible: row.expanded
        Layout.fillWidth: true
        Layout.leftMargin: 28
        Layout.rightMargin: 6
        Layout.bottomMargin: 4
        spacing: 6

        Label {
            visible: row.enterprise && !(row.network?.known ?? false)
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Work/school Wi-Fi (needs a username): set it up with nmtui."
            opacity: 0.7
        }

        RowLayout {
            visible: row.needsPassword && !(row.network?.connected ?? false)
            Layout.fillWidth: true
            spacing: 6
            Field {
                id: password
                Layout.fillWidth: true
                placeholder: "Password"
                password: true
                onAccepted: if (text !== "") { Net.join(row.network, text); text = ""; }
            }
            PillButton {
                text: "Join"
                highlighted: true
                enabled: password.text !== ""
                onClicked: { Net.join(row.network, password.text); password.text = ""; }
            }
        }

        RowLayout {
            spacing: 6
            PillButton {
                visible: (row.network?.connected ?? false)
                text: "Disconnect"
                onClicked: Net.leave(row.network)
            }
            PillButton {
                visible: !(row.network?.connected ?? false) && (row.network?.known ?? false) && !row.needsPassword
                text: "Join"
                highlighted: true
                onClicked: Net.join(row.network)
            }
            PillButton {
                visible: (row.network?.known ?? false)
                text: "Forget"
                onClicked: { Net.forget(row.network); row.expanded = false; }
            }
            PillButton {
                visible: (row.network?.connected ?? false)
                text: row.sharing ? "Hide code" : "󰐲 Share"
                onClicked: row.sharing ? Net.stopSharing() : Net.share()
            }
        }

    }

    // This row's network is being shared (Net.share): the networks box
    // shows its QR code (NetworkPanel.qml).
    readonly property bool sharing: Net.shareName !== "" && Net.shareName === (network?.name ?? "")
                                    && (network?.connected ?? false)

    required property int index

    // Opening a row scrolls the list so all of it shows, and puts the
    // cursor in the password box if there is one.
    onExpandedChanged: if (!expanded && sharing) Net.stopSharing(); else if (expanded) {
        Qt.callLater(() => row.ListView.view?.positionViewAtIndex(row.index, ListView.Contain));
        if (needsPassword) password.focusInput();
    }
}
