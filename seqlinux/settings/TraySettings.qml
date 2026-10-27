pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    spacing: 8

    Text {
        Layout.fillWidth: true
        text: "Choose which applications appear in the panel. Hidden applications keep running; no application is uninstalled or closed."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }

    SettingRow {
        Layout.fillWidth: true
        field: ({
                    key: "showTray",
                    title: "Show the system tray",
                    kind: "bool"
                })
        onEdited: function (key, value) {
            Preferences.showTray = value
            Preferences.sync()
        }
    }

    Repeater {
        model: root.service.items
        delegate: SettingRow {
            required property var modelData
            Layout.fillWidth: true
            valueOverride: !root.service.isHidden(modelData)
            enabled: root.service.keyFor(modelData).length > 0
            field: ({
                        key: root.service.keyFor(modelData),
                        title: root.service.labelFor(modelData),
                        description: root.service.isHidden(modelData) ? "Hidden from the panel" :
                                                                        "Visible in the panel",
                        kind: "bool"
                    })
            onEdited: function (key, value) {
                root.service.setHidden(key, !value)
            }
        }
    }

    Text {
        visible: root.service.items.length === 0
        text: "No tray applications are currently running."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }

    // Keep disconnected hidden entries editable so an app can be restored later.
    Repeater {
        model: root.service.hiddenKeys.filter(function (key) {
            return !root.service.items.some(function (item) {
                return root.service.keyFor(item) === key
            })
        })
        delegate: MenuAction {
            required property string modelData
            Layout.fillWidth: true
            title: modelData.replace(/^(id|title):/, "")
            subtitle: "Hidden · not running · click to restore"
            icon: "󰈈"
            onClicked: root.service.setHidden(modelData, false)
        }
    }

    ActionButton {
        text: "Restore all tray icons"
        enabled: root.service.hiddenKeys.length > 0
        onClicked: root.service.restoreAll()
    }
}
