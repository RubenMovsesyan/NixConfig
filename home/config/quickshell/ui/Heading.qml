// A section title in a popup, with an optional switch on the right.

import QtQuick
import QtQuick.Layouts

RowLayout {
    id: heading

    property string text
    property bool showToggle: false
    property bool checked: false
    property bool toggleEnabled: true
    signal toggled(bool on)

    Layout.fillWidth: true
    Layout.topMargin: 6

    Label { text: heading.text; font.bold: true; Layout.fillWidth: true }
    Toggle {
        visible: heading.showToggle
        checked: heading.checked
        enabled: heading.toggleEnabled
        onToggled: on => heading.toggled(on)
    }
}
