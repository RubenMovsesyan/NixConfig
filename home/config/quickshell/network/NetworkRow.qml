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
    // While a row is being removed its network is briefly null: use a
    // harmless stand-in then, instead of errors from every binding.
    readonly property var network: modelData ?? ({ name: "", connected: false, known: false,
        state: ConnectionState.Disconnected, stateChanging: false, security: WifiSecurityType.Open,
        signalStrength: 0 })
    property bool expanded: false

    readonly property string failure: Net.failures[network.name] ?? ""
    readonly property bool secured: Net.secured(network)
    readonly property bool enterprise: Net.enterprise(network)
    // Ask for a password: secured, not saved (or the saved one failed).
    readonly property bool needsPassword: secured && !enterprise && (!network.known || failure !== "")
    readonly property bool connecting: network.state === ConnectionState.Connecting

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
                if (row.network.connected || row.needsPassword || (row.enterprise && !row.network.known))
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
                color: row.network.connected ? Theme.accent : Theme.foreground
            }
            Label {
                Layout.fillWidth: true
                text: row.network.name
                color: row.network.connected ? Theme.accent : Theme.foreground
                font.bold: row.network.connected
            }
            Label {
                visible: row.connecting || row.network.stateChanging
                text: row.connecting ? "connecting…" : "…"
                opacity: 0.7
                SequentialAnimation on opacity {
                    running: row.connecting
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 500 }
                    NumberAnimation { to: 0.9; duration: 500 }
                }
            }
            Label { visible: row.network.known; text: "󰆓"; opacity: 0.6 }   // saved
            Label { visible: row.secured; text: "󰌾"; opacity: 0.6 }          // password
            Label {
                // Actions for saved/connected networks
                visible: row.network.known || row.network.connected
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
            visible: row.enterprise && !row.network.known
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Work/school Wi-Fi (needs a username): set it up with nmtui."
            opacity: 0.7
        }

        RowLayout {
            visible: row.needsPassword && !row.network.connected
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
                visible: row.network.connected
                text: "Disconnect"
                onClicked: Net.leave(row.network)
            }
            PillButton {
                visible: !row.network.connected && row.network.known && !row.needsPassword
                text: "Join"
                highlighted: true
                onClicked: Net.join(row.network)
            }
            PillButton {
                visible: row.network.known
                text: "Forget"
                onClicked: { Net.forget(row.network); row.expanded = false; }
            }
        }
    }

    required property int index

    // Opening a row scrolls the list so all of it shows, and puts the
    // cursor in the password box if there is one.
    onExpandedChanged: if (expanded) {
        Qt.callLater(() => row.ListView.view?.positionViewAtIndex(row.index, ListView.Contain));
        if (needsPassword) password.focusInput();
    }
}
