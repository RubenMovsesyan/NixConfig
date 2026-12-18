// The popups: top-right on the screen in use, one stack per app, newest app
// on top. A stack shows its newest card ("+2 more" under it); the pointer
// over a stack opens it to show them all. While the pointer is over the
// popups nothing times out.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.ui

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        readonly property bool here: modelData.name === (Hyprland.focusedMonitor?.name ?? modelData.name)
        visible: here && Notifs.popups.length > 0

        anchors.top: true
        anchors.right: true
        margins.top: 6
        margins.right: 6
        exclusiveZone: 0
        implicitWidth: 380
        implicitHeight: Math.max(1, list.contentHeight)
        color: "transparent"
        WlrLayershell.namespace: "quickshell-notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand   // for typing a reply

        // One stack per app (a digest and the do-not-disturb summary are
        // stacks of their own), in the order their newest card came.
        readonly property var stacks: {
            const order = [];
            for (const p of Notifs.popups) {
                const id = p.digest || p.key === "missed" ? p.key : "app:" + p.app;
                if (!order.includes(id)) order.push(id);
            }
            return order.slice(0, 5);
        }
        property string openStack: ""

        HoverHandler { onHoveredChanged: Notifs.held = hovered }

        ListView {
            id: list
            anchors.fill: parent
            spacing: 8
            interactive: false
            model: ScriptModel { values: win.stacks }
            add: Transition {
                NumberAnimation { property: "x"; from: 400; to: 0; duration: Theme.slidePopups; easing.type: Theme.slideEasing }
            }
            displaced: Transition { NumberAnimation { property: "y"; duration: 180; easing.type: Theme.slideEasing } }

            delegate: Item {
                id: stack
                required property string modelData
                width: list.width
                implicitHeight: col.implicitHeight
                height: implicitHeight

                // This stack's popups, newest first.
                readonly property var items: Notifs.popups.filter(p =>
                    (p.digest || p.key === "missed") ? p.key === modelData : ("app:" + p.app) === modelData && !p.digest)
                readonly property bool open: win.openStack === modelData && items.length > 1

                HoverHandler { onHoveredChanged: if (hovered) win.openStack = stack.modelData; else if (win.openStack === stack.modelData) win.openStack = "" }

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: stack.open ? stack.items.slice(0, 6) : stack.items.slice(0, 1)
                        Loader {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            sourceComponent: modelData.key === "missed" ? missedCard : cardComp
                            Component {
                                id: cardComp
                                NotificationCard {
                                    readonly property var entry0: Notifs.find(modelData.digest ? modelData.latest : modelData.key)
                                    entry: entry0 ?? ({ key: "", app: "", summary: "", body: "", time: 0, urgency: 1, progress: -1, code: "", link: "", imagePath: "", appIcon: "" })
                                    stacked: stack.open || index > 0 ? 0 : stack.items.length - 1
                                    digestCount: modelData.digest ? modelData.count : 0
                                }
                            }
                            Component {
                                id: missedCard
                                Rectangle {
                                    implicitHeight: 44
                                    radius: 8
                                    color: Theme.background
                                    border.color: Theme.surface
                                    border.width: 1
                                    Label {
                                        anchors.centerIn: parent
                                        text: "󰂚 " + modelData.count + (modelData.count === 1 ? " notification" : " notifications") + " while quiet"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Notifs.removePopup("missed"); Notifs.panelWanted(); }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
