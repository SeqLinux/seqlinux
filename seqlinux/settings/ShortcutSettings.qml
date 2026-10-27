pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property var selected: null
    spacing: 8
    onVisibleChanged: if (visible)
                          service.refresh()
    Text {
        Layout.fillWidth: true
        text: root.service.data.note || ""
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    Text {
        text: "Active compositor bindings: " + (root.service.data.runtimeCount || 0)
        color: Theme.accent
        font.pixelSize: 12
    }
    Text {
        visible: !!root.selected
        text: root.selected ? root.selected.title : ""
        color: Theme.text
        font.pixelSize: 14
    }
    InputField {
        id: chord
        Layout.fillWidth: true
        visible: !!root.selected
        placeholderText: "SUPER + SHIFT + F"
    }
    ActionButton {
        visible: !!root.selected
        text: "Apply shortcut"
        enabled: root.selected && root.selected.editable && !root.service.busy
        onClicked: root.service.perform("apply", {
                                            id: root.selected.id,
                                            key: chord.text
                                        })
    }
    ActionButton {
        visible: !!root.selected
        text: "Restore previous shortcut"
        enabled: !!root.selected && !!(root.service.data.defaultKeys || {})[root.selected.id] &&
        !root.service.busy
        onClicked: root.service.perform("reset", {
                                            id: root.selected.id
                                        })
    }
    Text {
        visible: !!root.selected
        Layout.fillWidth: true
        text: "Actions and flags remain unchanged. Conflicting shortcuts are rejected; every edit is backed up before Lua validation and reload."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: 11
    }
    InputField {
        id: search
        Layout.fillWidth: true
        placeholderText: "Search shortcuts…"
    }
    Repeater {
        model: (root.service.data.bindings || []).filter(function (bind) {
            return (bind.title + " " + bind.key).toLowerCase().indexOf(search.text.toLowerCase()) >= 0
        })
        MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.title
            subtitle: modelData.key + (modelData.editable ? "" : " · preserved / read-only")
            icon: "󰌌"
            active: root.selected && root.selected.id === modelData.id
            onClicked: {
                root.selected = modelData
                chord.text = modelData.key
            }
        }
    }
}
