// System tray (Steam, Discord, ...), as a drawer: an arrow left of the
// other status icons shows there are apps in the tray (none: nothing
// shows). Hover the arrow and the tray opens, leave and it closes; click
// the arrow to keep it open (click again to close). Left click an app's
// icon to open the app, right click for its menu (Steam: Exit). The tray
// stays open while a menu is.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs

Item {
    id: tray

    // SystemTray.items is a model; .values is its list, to count.
    readonly property bool hasItems: SystemTray.items.values.length > 0
    property bool pinned: false   // opened by a click on the arrow
    property int menusOpen: 0     // app menus open right now
    readonly property bool open: hasItems && (hover.hovered || pinned || menusOpen > 0)

    visible: hasItems
    Layout.fillHeight: true
    implicitWidth: hasItems ? handle.implicitWidth + 18 + drawer.width : 0   // 18: waybar margin

    // Tray gone empty: start closed next time.
    onHasItemsChanged: if (!hasItems) pinned = false

    HoverHandler {
        id: hover
    }

    // The arrow: points left (towards where the icons come out) when
    // closed, right when open.
    Text {
        id: handle
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: tray.open ? "\uf054" : "\uf053"   // Nerd Font: chevron right / left
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 2
        color: tray.pinned ? Theme.accent : Theme.foreground

        MouseArea {
            // A bit bigger than the glyph, so it's easy to hit.
            anchors.fill: parent
            anchors.margins: -6
            onClicked: tray.pinned = !tray.pinned
        }
    }

    // The icons, in a clipped box that is 0 wide when closed.
    Item {
        id: drawer
        anchors.left: handle.right
        anchors.leftMargin: 18
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        clip: true
        width: tray.open && icons.implicitWidth > 0 ? icons.implicitWidth + 16 : 0   // 16: waybar margin

        Row {
            id: icons
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Repeater {
                model: SystemTray.items

                Item {
                    id: item
                    required property SystemTrayItem modelData
                    implicitWidth: 12
                    implicitHeight: 12

                    // An icon by name (image://icon/<name>) that the icon theme
                    // doesn't have would show as a magenta-black square:
                    // iconPath(name, true) is "" for those.
                    readonly property string iconName: modelData.icon.startsWith("image://icon/")
                        ? modelData.icon.substring(13).split("?")[0] : ""
                    readonly property bool iconMissing: modelData.icon === ""
                        || (iconName !== "" && Quickshell.iconPath(iconName, true) === "")

                    IconImage {
                        id: image
                        anchors.fill: parent
                        visible: !item.iconMissing
                        source: item.iconMissing ? "" : item.modelData.icon
                        implicitSize: 12
                    }
                    // The app's icon isn't in the icon theme (or it has
                    // none): a generic glyph, so the app is still there to
                    // click.
                    Text {
                        anchors.centerIn: parent
                        visible: item.iconMissing || image.status === Image.Error
                        text: "󰣆"   // Nerd Font: app
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        color: Theme.foreground
                    }

                    // The app's menu, opened below the icon. QsMenuAnchor
                    // (rather than the item's display()) says when the menu
                    // opens and closes, so the tray can stay open meanwhile.
                    QsMenuAnchor {
                        id: menu
                        menu: item.modelData.menu
                        anchor.item: item
                        anchor.edges: Edges.Bottom | Edges.Left
                        anchor.gravity: Edges.Bottom | Edges.Right
                        anchor.adjustment: PopupAdjustment.SlideX   // stay on screen
                        onOpened: tray.menusOpen++
                        onClosed: tray.menusOpen = Math.max(0, tray.menusOpen - 1)
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: event => {
                            if (event.button === Qt.MiddleButton) {
                                item.modelData.secondaryActivate();
                            } else if (event.button === Qt.LeftButton && !item.modelData.onlyMenu) {
                                item.modelData.activate();
                            } else if (item.modelData.hasMenu) {
                                menu.open();
                            }
                        }
                    }
                }
            }
        }
    }
}
