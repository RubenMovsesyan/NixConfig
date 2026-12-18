// The key bindings cheat sheet (Super+K): a card in the middle of the
// screen in use, the bindings grouped by section, with a search box.
// Type to search; Up / Down to choose, Enter (or a click) runs it; Escape
// closes. The list comes from Bindings.qml.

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
        visible: Bindings.open && modelData.name === Hyprland.focusedMonitor?.name

        // Top edge fixed (not centred), so searching shrinks it from below
        // instead of making it jump.
        anchors.top: true
        margins.top: Math.round(modelData.height * 0.1)
        exclusiveZone: 0
        implicitWidth: 620
        implicitHeight: Math.min(card.implicitHeight, modelData.height * 0.8)
        color: "transparent"
        WlrLayershell.namespace: "quickshell-cheatsheet"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        HyprlandFocusGrab {
            active: win.visible
            windows: [win]
            onCleared: Bindings.open = false
        }

        property string search: ""
        onVisibleChanged: if (visible) { search = ""; field.text = ""; list.currentIndex = 0; field.focusInput(); }

        // Every word typed must appear in the section, the text or the keys.
        readonly property var shown: {
            const words = search.toLowerCase().split(/\s+/).filter(w => w);
            return Bindings.entries.filter(e => {
                const hay = (e.section + " " + e.text + " " + e.mods.join(" ") + " " + e.key).toLowerCase();
                return words.every(w => hay.includes(w));
            });
        }

        // One key cap: "Super", "Shift", "K".
        component Cap: Rectangle {
            property alias text: capLabel.text
            property alias textColor: capLabel.color
            implicitWidth: Math.max(capLabel.implicitWidth + 10, 20)
            implicitHeight: capLabel.implicitHeight + 4
            radius: 4
            color: Theme.surface
            Label {
                id: capLabel
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSize - 1
            }
        }

        Rectangle {
            id: card
            anchors.fill: parent
            implicitHeight: field.implicitHeight + list.contentHeight + footer.implicitHeight + 48
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            Field {
                id: field
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                placeholder: "Search key bindings"
                onTextChanged: { win.search = text; list.currentIndex = 0; }
                onAccepted: if (list.currentItem) Bindings.run(win.shown[list.currentIndex])
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { Bindings.open = false; e.accepted = true; }
                    else if (e.key === Qt.Key_Down) { list.incrementCurrentIndex(); e.accepted = true; }
                    else if (e.key === Qt.Key_Up) { list.decrementCurrentIndex(); e.accepted = true; }
                }
            }

            ListView {
                id: list
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: field.bottom
                anchors.bottom: footer.top
                anchors.margins: 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.shown
                highlightMoveDuration: 0

                section.property: "section"
                section.delegate: Heading {
                    required property string section
                    width: ListView.view.width
                    text: section
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    implicitHeight: 26
                    radius: 4
                    color: ListView.isCurrentItem || hover.hovered ? Theme.surface : "transparent"
                    opacity: modelData.runnable ? 1 : 0.75

                    HoverHandler {
                        id: hover
                        cursorShape: row.modelData.runnable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                    TapHandler { onTapped: Bindings.run(row.modelData) }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 4
                        Label { text: row.modelData.text; Layout.fillWidth: true }
                        Repeater {
                            model: row.modelData.mods
                            Cap { required property string modelData; text: modelData }
                        }
                        Cap { text: row.modelData.key; color: Theme.accent; textColor: Theme.background }
                    }
                }
            }

            Label {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 12
                text: win.shown.length === 0 ? "Nothing matches." : "↑↓ choose · Enter runs it · Esc closes"
                opacity: 0.5
                font.pixelSize: Theme.fontSize - 2
            }
        }
    }
}
