// The drives popup (the bar's drive icon, Super+Ctrl+D, "Drives" in the
// launcher): each removable drive with its volumes. A volume: Mount (and
// open its files), or Open / Unmount once mounted, with its free space.
// A drive: Eject (unmount all, power off: safe to pull out).

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.ui

BarPopup {
    id: panel
    name: "drives"

    onOpenChanged: Drives.viewers += open ? 1 : -1
    Component.onDestruction: if (open) Drives.viewers -= 1

    // Mounted and opened: the files are on screen, the popup goes.
    Connections {
        target: Drives
        function onOpened() { panel.close(); }
    }

    Heading { text: "Drives" }
    Label {
        visible: Drives.list.length === 0
        text: "No removable drives plugged in"
        opacity: 0.6
    }

    Repeater {
        model: Drives.list
        ColumnLayout {
            id: drive
            required property var modelData
            readonly property string busy: Drives.busy[modelData.path] ?? ""
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    text: drive.modelData.transport === "sd" ? "󰟜" : "󰕓"
                    color: Theme.accent
                    font.pixelSize: Theme.fontSize + 4
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { text: drive.modelData.name; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                    Label { text: Drives.sizeText(drive.modelData.size); opacity: 0.6 }
                }
                PillButton {
                    text: drive.busy === "eject" ? "Ejecting…" : "󰭰 Eject"
                    onClicked: if (!drive.busy) Drives.eject(drive.modelData)
                }
            }

            Label {
                visible: drive.modelData.volumes.length === 0
                Layout.leftMargin: 30
                text: "Nothing to mount (no filesystem found)"
                opacity: 0.6
            }

            Repeater {
                model: drive.modelData.volumes
                Rectangle {
                    id: vol
                    required property var modelData
                    readonly property bool mounted: modelData.mountpoint !== ""
                    readonly property string busy: Drives.busy[modelData.path] ?? ""
                    readonly property string error: Drives.errors[modelData.path] ?? ""
                    Layout.fillWidth: true
                    Layout.leftMargin: 30
                    implicitHeight: volCol.implicitHeight + 12
                    radius: 6
                    color: Theme.surface

                    ColumnLayout {
                        id: volCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 8
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Label { text: Drives.volumeName(vol.modelData); elide: Text.ElideRight; Layout.fillWidth: true }
                                Label {
                                    text: vol.modelData.fstype + " · " + (vol.mounted && vol.modelData.avail >= 0
                                        ? Drives.sizeText(vol.modelData.avail) + " free of " + Drives.sizeText(vol.modelData.size)
                                        : Drives.sizeText(vol.modelData.size))
                                    opacity: 0.6
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                            PillButton {
                                visible: vol.modelData.locked
                                text: "Encrypted"
                            }
                            PillButton {
                                visible: vol.mounted
                                text: "Open"
                                onClicked: { Drives.openFolder(vol.modelData.mountpoint); panel.close(); }
                            }
                            PillButton {
                                visible: !vol.modelData.locked
                                highlighted: !vol.mounted
                                text: vol.busy === "mount" ? "Mounting…" : vol.busy === "unmount" ? "Unmounting…"
                                    : vol.mounted ? "Unmount" : "Mount"
                                onClicked: {
                                    if (vol.busy) return;
                                    if (vol.mounted) Drives.unmount(vol.modelData);
                                    else Drives.mount(vol.modelData, true);
                                }
                            }
                        }
                        // How full it is.
                        Rectangle {
                            visible: vol.mounted && vol.modelData.avail >= 0
                            Layout.fillWidth: true
                            implicitHeight: 3
                            radius: 2
                            color: Theme.background
                            Rectangle {
                                width: parent.width * Math.max(0, 1 - vol.modelData.avail / Math.max(1, vol.modelData.size))
                                height: parent.height
                                radius: 2
                                color: Theme.accent
                            }
                        }
                        Label {
                            visible: vol.error !== ""
                            Layout.fillWidth: true
                            text: vol.error
                            color: Theme.warm
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }
}
