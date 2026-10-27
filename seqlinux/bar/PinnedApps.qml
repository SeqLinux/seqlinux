// Panel shortcuts resolved from native desktop entries rather than custom commands.
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../config"
import "../components"

Row {
    spacing: 3
    property int maximumCount: 6
    function entries() {
        try {
            return JSON.parse(Preferences.pinnedApps).slice(0, maximumCount).map(function (id) {
                return DesktopEntries.byId(id)
            }).filter(function (entry) {
                return !!entry
            })
        } catch (error) {
            console.warn("SeqShell panel shortcuts:", error)
            return []
        }
    }
    Repeater {
        model: entries()
        delegate: HoverButton {
            required property var modelData
            width: 30
            height: 30
            tooltip: modelData.name
            ApplicationIcon {
                anchors.centerIn: parent
                implicitSize: 20
                iconName: parent.modelData.icon || ""
            }
            onClicked: modelData.execute()
        }
    }
}
