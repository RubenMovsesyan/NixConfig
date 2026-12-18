import QtQuick
import QtQuick.Layouts
import qs
import qs.power

// Column titles above idle-time Choices (ui/Choice.qml): "On battery" and
// "Plugged in" over their buttons. Only "Plugged in" without a battery.
RowLayout {
    property int buttonWidth: 96
    Layout.fillWidth: true
    spacing: 6
    Item { Layout.fillWidth: true; implicitHeight: 1 }
    Label {
        visible: Power.hasBattery
        Layout.preferredWidth: parent.buttonWidth
        horizontalAlignment: Text.AlignHCenter
        text: "On battery"
        opacity: 0.6
        font.pixelSize: Theme.fontSize - 1
    }
    Label {
        Layout.preferredWidth: parent.buttonWidth
        horizontalAlignment: Text.AlignHCenter
        text: "Plugged in"
        opacity: 0.6
        font.pixelSize: Theme.fontSize - 1
    }
}
