// The config update icon, right of the clock (bar/Clock.qml): shows while
// this machine's config is out of date (update/Update.qml). Hover: what's
// new, one commit per line, marked by state. Click: update (a floating
// terminal runs nixconfig-update).

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.update

BarIcon {
    id: icon

    visible: Update.pending
    text: "\udb81\udeb0"   // Nerd Font: update (U+F06B0)
    color: Theme.accent
    onClicked: Update.run()

    tooltipItem: Component {
        ColumnLayout {
            spacing: 4

            Text {
                text: "Config update"
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                font.bold: true
                color: Theme.foreground
            }
            Text {
                text: [
                    Update.behind > 0 ? "↓ " + Update.behind + " on GitHub" : "",
                    Update.notbuilt > 0 ? "● " + Update.notbuilt + " not rebuilt" : "",
                    Update.unpushed > 0 ? "↑ " + Update.unpushed + " unpushed" : ""
                ].filter(s => s !== "").join("   ")
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                color: Theme.accent
            }

            // The commits: the first 10, then how many more.
            Repeater {
                model: Update.commits.slice(0, 10)
                Text {
                    required property var modelData
                    Layout.maximumWidth: 480
                    elide: Text.ElideRight
                    text: (modelData.state === "behind" ? "↓" : modelData.state === "notbuilt" ? "●" : "↑")
                        + "  " + modelData.hash + "  " + modelData.message
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    color: Theme.foreground
                }
            }
            Text {
                visible: Update.commits.length > 10
                text: "⋮  " + (Update.commits.length - 10) + " more"
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                color: Theme.foreground
                opacity: 0.6
            }
            Text {
                text: "Click to update"
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
                color: Theme.foreground
                opacity: 0.6
            }
        }
    }
}
