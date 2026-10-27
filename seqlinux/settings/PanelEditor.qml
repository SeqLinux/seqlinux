// Edit module order and desktop-entry shortcuts without changing compositor configuration.
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../config"
import "../components"

ColumnLayout {
    id: root
    spacing: 8
    readonly property var modules: SettingsSchema.orderedModules()
    readonly property var pinned: readPinned()
    function readPinned() {
        try {
            return JSON.parse(Preferences.pinnedApps)
        } catch (error) {
            console.warn("SeqShell pinned applications:", error)
            return []
        }
    }
    function move(index, direction) {
        var order = root.modules.map(function (module) {
            return module.id
        }), target = index + direction
        if (target < 0 || target >= order.length)
            return
        var item = order.splice(index, 1)[0]
        order.splice(target, 0, item)
        Preferences.moduleOrder = order.join(",")
        Preferences.sync()
    }
    Text {
        Layout.fillWidth: true
        text: "Add modules and change their order with the arrows. Optional hardware modules hide automatically when unavailable."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Repeater {
        model: root.modules
        delegate: RowLayout {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            SettingRow {
                Layout.fillWidth: true
                field: ({
                            key: parent.modelData.key,
                            title: parent.modelData.title,
                            kind: "bool"
                        })
                onEdited: function (key, value) {
                    Preferences[key] = value
                    Preferences.sync()
                }
            }
            ActionButton {
                text: "↑"
                enabled: parent.index > 0
                onClicked: root.move(parent.index, -1)
            }
            ActionButton {
                text: "↓"
                enabled: parent.index < root.modules.length - 1
                onClicked: root.move(parent.index, 1)
            }
        }
    }
    Text {
        text: "Pinned applications"
        Layout.topMargin: 14
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 15
    }
    Text {
        text: "Up to six app shortcuts next to workspaces. Click to pin or unpin."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
    Repeater {
        model: root.pinned
        delegate: MenuAction {
            required property string modelData
            readonly property var entry: DesktopEntries.byId(modelData)
            Layout.fillWidth: true
            title: entry ? entry.name : modelData
            subtitle: "Pinned · click to remove"
            icon: "󰐃"
            active: true
            onClicked: {
                Preferences.pinnedApps = JSON.stringify(root.pinned.filter(function (id) {
                    return id !== modelData
                }))
                Preferences.sync()
            }
        }
    }
    InputField {
        id: search
        Layout.fillWidth: true
        placeholderText: "Search applications to pin…"
    }
    Repeater {
        model: search.text.length > 0 ? DesktopEntries.applications.values.filter(function (entry) {
            return !entry.noDisplay && entry.name.toLowerCase().indexOf(search.text.toLowerCase()) >= 0
                    && root.pinned.indexOf(entry.id) < 0
        }).slice(0, 12) : []
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.name
            subtitle: "Add to panel"
            icon: "󰐕"
            onClicked: {
                if (root.pinned.length >= 6)
                    return
                Preferences.pinnedApps = JSON.stringify(root.pinned.concat([modelData.id]))
                Preferences.sync()
                search.text = ""
            }
        }
    }
}
