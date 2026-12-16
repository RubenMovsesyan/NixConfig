// System tray (Discord, Steam, ...), hidden like waybar's tray drawer: hover
// the empty spot left of the Bluetooth icon and the tray slides open; it
// closes when the mouse leaves. Left click an icon to open the app, right
// click for its menu.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs

Item {
    id: tray

    readonly property bool open: hover.hovered

    Layout.fillHeight: true
    implicitWidth: handle.implicitWidth + 18 + drawer.width   // 18: waybar margin

    HoverHandler {
        id: hover
    }

    // The invisible handle (waybar's expand icon was a blank space).
    Text {
        id: handle
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: " "
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
    }

    // The icons, in a clipped box whose width slides between 0 and full.
    Item {
        id: drawer
        anchors.left: handle.right
        anchors.leftMargin: 18
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        clip: true
        width: tray.open && icons.implicitWidth > 0 ? icons.implicitWidth + 16 : 0   // 16: waybar margin
        Behavior on width {
            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
        }

        Row {
            id: icons
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Repeater {
                model: SystemTray.items

                IconImage {
                    id: item
                    required property SystemTrayItem modelData
                    source: modelData.icon
                    implicitSize: 12

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: event => {
                            if (event.button === Qt.LeftButton && !item.modelData.onlyMenu) {
                                item.modelData.activate();
                            } else if (item.modelData.hasMenu) {
                                // Show the app's menu under the icon
                                const window = QsWindow.window;
                                const pos = item.mapToItem(window.contentItem, 0, item.height);
                                item.modelData.display(window, pos.x, pos.y);
                            }
                        }
                    }
                }
            }
        }
    }
}
