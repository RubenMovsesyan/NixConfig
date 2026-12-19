// The Displays popup: a card in the middle of the screen in use. Opened
// from the display popup's "Display settings" button, Walker's "Displays"
// entry or `qs ipc call display settings`. Escape or a click outside
// closes it (not while a change waits for Keep).
//   top:    a tab per monitor (picks the one the controls below change)
//   map:    the monitors that are on, to scale; drag one to move it, it
//           snaps next to the others
//   below:  on/off, resolution, refresh rate, scale, orientation, mirror,
//           variable refresh rate, 10-bit colour
//   bottom: Apply, then "Keep these settings? Reverting in 15 s".
// The work (rules, saving, reverting) is in Monitors.qml.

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
        visible: (Monitors.open || Monitors.pending) && modelData.name === Hyprland.focusedMonitor?.name

        // No anchors: a layer surface without anchors sits in the middle.
        exclusiveZone: 0
        implicitWidth: 560
        implicitHeight: card.implicitHeight
        color: "transparent"
        WlrLayershell.namespace: "quickshell-displays"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // What ui/Choice.qml needs from its popup: which dropdown is open.
        property var openChoice: null
        property int openSlot: -1

        HyprlandFocusGrab {
            active: win.visible
            windows: [win]
            onCleared: win.close()
        }
        function close() {
            if (Monitors.pending) return;     // answer Keep / Revert first
            openChoice = null;
            Monitors.open = false;
        }

        readonly property var sel: Monitors.get(Monitors.selected)

        Rectangle {
            id: card
            width: parent.width
            implicitHeight: col.implicitHeight + 24
            radius: 8
            color: Theme.background
            border.color: Theme.surface
            border.width: 1

            focus: true
            Keys.onEscapePressed: Monitors.pending ? Monitors.revert() : win.close()

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                // ---- Title and tabs ----
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Label { text: "󰍹"; font.pixelSize: Theme.fontSize + 10; color: Theme.accent }
                    Label { text: "Displays"; font.bold: true; Layout.fillWidth: true }
                    Repeater {
                        model: Monitors.draft
                        PillButton {
                            required property var modelData
                            text: modelData.name + (!modelData.enabled ? " (off)" : modelData.mirror ? " (mirror)" : "")
                            highlighted: modelData.name === Monitors.selected
                            onClicked: { win.openChoice = null; Monitors.selected = modelData.name; }
                        }
                    }
                }

                // ---- The map ----
                Rectangle {
                    id: map
                    Layout.fillWidth: true
                    implicitHeight: 200
                    radius: 6
                    color: "transparent"
                    border.color: Theme.surface
                    border.width: 1

                    // Fit the placed monitors (desktop pixels) into the box.
                    readonly property var boxes: Monitors.placed().map(m => Object.assign({ m }, Monitors.logical(m), { x: m.x, y: m.y }))
                    readonly property real minX: boxes.length ? Math.min(...boxes.map(b => b.x)) : 0
                    readonly property real minY: boxes.length ? Math.min(...boxes.map(b => b.y)) : 0
                    readonly property real spanW: boxes.length ? Math.max(...boxes.map(b => b.x + b.w)) - minX : 1
                    readonly property real spanH: boxes.length ? Math.max(...boxes.map(b => b.y + b.h)) - minY : 1
                    // Room around the layout for dragging a monitor beside it.
                    readonly property real f: Math.min((width - 40) / (spanW * 1.6), (height - 30) / (spanH * 1.4))
                    readonly property real offX: (width - spanW * f) / 2
                    readonly property real offY: (height - spanH * f) / 2

                    Repeater {
                        model: map.boxes
                        Rectangle {
                            id: screenBox
                            required property var modelData
                            readonly property var m: modelData.m
                            readonly property bool isSel: m.name === Monitors.selected
                            readonly property real homeX: map.offX + (modelData.x - map.minX) * map.f
                            readonly property real homeY: map.offY + (modelData.y - map.minY) * map.f
                            x: homeX
                            y: homeY
                            width: modelData.w * map.f
                            height: modelData.h * map.f
                            radius: 4
                            color: isSel ? Theme.accent : Theme.surface
                            border.color: Theme.accent
                            border.width: 1
                            opacity: drag.drag.active ? 0.7 : 1
                            z: drag.drag.active ? 1 : 0

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                spacing: 0
                                Label {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: screenBox.m.name
                                    font.bold: true
                                    color: screenBox.isSel ? Theme.background : Theme.foreground
                                }
                                Label {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: `${screenBox.m.width}×${screenBox.m.height}`
                                    font.pixelSize: Theme.fontSize - 2
                                    color: screenBox.isSel ? Theme.background : Theme.foreground
                                    opacity: 0.8
                                }
                            }

                            MouseArea {
                                id: drag
                                anchors.fill: parent
                                enabled: !Monitors.pending
                                cursorShape: Monitors.placed().length > 1 ? Qt.OpenHandCursor : Qt.PointingHandCursor
                                drag.target: Monitors.placed().length > 1 ? screenBox : null
                                onPressed: { win.openChoice = null; Monitors.selected = screenBox.m.name; }
                                onReleased: {
                                    if (!drag.drag.active && screenBox.x === screenBox.homeX && screenBox.y === screenBox.homeY) return;
                                    const x = (screenBox.x - map.offX) / map.f + map.minX;
                                    const y = (screenBox.y - map.offY) / map.f + map.minY;
                                    Monitors.drop(screenBox.m.name, Math.round(x), Math.round(y));
                                    // Back to following the layout (dragging broke the binding).
                                    screenBox.x = Qt.binding(() => screenBox.homeX);
                                    screenBox.y = Qt.binding(() => screenBox.homeY);
                                }
                            }
                        }
                    }

                    Label {
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: 6
                        visible: Monitors.placed().length > 1
                        text: "Drag a screen to move it"
                        opacity: 0.5
                        font.pixelSize: Theme.fontSize - 2
                    }
                }

                // ---- The selected monitor ----
                ColumnLayout {
                    visible: !!win.sel
                    enabled: !Monitors.pending
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label { Layout.fillWidth: true; font.bold: true; text: win.sel?.name ?? "" }
                            Label { Layout.fillWidth: true; text: win.sel?.desc ?? ""; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
                        }
                        Label { text: "On"; opacity: 0.8 }
                        Toggle {
                            checked: win.sel?.enabled ?? false
                            // Never turn off the last screen showing the desktop.
                            enabled: !(win.sel?.enabled && !win.sel?.mirror && Monitors.placed().length <= 1)
                            onToggled: on => Monitors.set(win.sel.name, { enabled: on })
                        }
                    }

                    ColumnLayout {
                        visible: win.sel?.enabled ?? false
                        Layout.fillWidth: true
                        spacing: 8

                        Choice {
                            popup: win
                            label: "Resolution"
                            buttonWidth: 130
                            options: win.sel ? Monitors.resolutions(win.sel).map(o => ({ value: o.width + "x" + o.height, text: `${o.width} × ${o.height}` })) : []
                            slots: win.sel ? [win.sel.width + "x" + win.sel.height] : []
                            onPicked: (slot, value) => {
                                const [w, h] = value.split("x").map(Number);
                                const rates = Monitors.refreshRates(Object.assign({}, win.sel, { width: w, height: h }));
                                const scales = Monitors.scales(Object.assign({}, win.sel, { width: w, height: h, scale: 1 }));
                                // Keep the scale if it still works at this size, else 1.
                                const scale = scales.some(s => Math.abs(s - win.sel.scale) < 0.001) ? win.sel.scale : 1;
                                Monitors.set(win.sel.name, { width: w, height: h, refresh: rates[0], scale });
                            }
                        }
                        Choice {
                            popup: win
                            label: "Refresh rate"
                            buttonWidth: 130
                            options: win.sel ? Monitors.refreshRates(win.sel).map(r => ({ value: r, text: (Math.round(r * 100) / 100) + " Hz" })) : []
                            slots: win.sel ? [win.sel.refresh] : []
                            onPicked: (slot, value) => Monitors.set(win.sel.name, { refresh: value })
                        }
                        Choice {
                            popup: win
                            label: "Scale"
                            note: win.sel ? `Desktop size ${Monitors.logical(win.sel).w} × ${Monitors.logical(win.sel).h}` : ""
                            buttonWidth: 130
                            options: win.sel ? Monitors.scales(win.sel).map(s => ({ value: s, text: Monitors.scaleText(s) })) : []
                            slots: win.sel ? [win.sel.scale] : []
                            onPicked: (slot, value) => Monitors.set(win.sel.name, { scale: value })
                        }
                        Choice {
                            popup: win
                            label: "Orientation"
                            buttonWidth: 130
                            options: Monitors.orientations
                            slots: win.sel ? [win.sel.transform] : []
                            onPicked: (slot, value) => Monitors.set(win.sel.name, { transform: value })
                        }
                        Choice {
                            popup: win
                            label: "Mirror"
                            note: "Show another screen's picture instead"
                            buttonWidth: 130
                            options: [{ value: "", text: "Nothing" }].concat(
                                Monitors.draft.filter(m => win.sel && m.name !== win.sel.name && m.enabled && !m.mirror)
                                    .map(m => ({ value: m.name, text: m.name })))
                            slots: win.sel ? [win.sel.mirror] : []
                            onPicked: (slot, value) => Monitors.set(win.sel.name, { mirror: value })
                        }
                        Choice {
                            popup: win
                            label: "Variable refresh rate"
                            note: "Smoother games and video; may flicker on some screens"
                            buttonWidth: 130
                            options: Monitors.vrrModes
                            slots: win.sel ? [win.sel.vrr] : []
                            onPicked: (slot, value) => Monitors.set(win.sel.name, { vrr: value })
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Label { Layout.fillWidth: true; text: "10-bit colour"; opacity: 0.8 }
                                Label { Layout.fillWidth: true; text: "Smoother gradients, if the screen supports it"; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
                            }
                            Toggle {
                                checked: (win.sel?.bitdepth ?? 8) === 10
                                onToggled: on => Monitors.set(win.sel.name, { bitdepth: on ? 10 : 8 })
                            }
                        }
                    }
                }

                // ---- Apply / Keep ----
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.surface }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        Layout.fillWidth: true
                        text: Monitors.pending ? `Keep these settings? Reverting in ${Monitors.countdown} s`
                            : Monitors.changed ? "Not applied yet" : "Saved for this machine; Esc closes"
                        color: Monitors.pending ? Theme.accent : Theme.foreground
                        opacity: Monitors.pending ? 1 : 0.5
                    }
                    PillButton {
                        visible: !Monitors.pending
                        enabled: Monitors.changed
                        text: "Reset"
                        onClicked: { win.openChoice = null; Monitors.reset(); }
                    }
                    PillButton {
                        visible: !Monitors.pending
                        enabled: Monitors.changed && Monitors.valid
                        highlighted: true
                        text: "Apply"
                        onClicked: { win.openChoice = null; Monitors.apply(); }
                    }
                    PillButton { visible: Monitors.pending; text: "Revert"; onClicked: Monitors.revert() }
                    PillButton { visible: Monitors.pending; highlighted: true; text: "Keep"; onClicked: Monitors.keep() }
                }
            }
        }
    }
}
