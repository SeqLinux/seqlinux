// Stage keyboard selections locally until the user explicitly chooses Apply.
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property var selected: []
    property string option: "grp:win_space_toggle"
    spacing: 8
    function refreshSelection() {
        var value = Preferences.keyboardManaged ? Preferences.keyboardLayouts : service.currentLayouts
        selected = (value || "us").split(",")
        option = Preferences.keyboardManaged ? Preferences.keyboardOptions : service.currentOptions
    }
    onVisibleChanged: if (visible) {
                          service.refresh()
                          refreshSelection()
                      }
    Connections {
        target: root.service
        function onCurrentLayoutsChanged() {
            root.refreshSelection()
        }
    }
    Text {
        text: "Interface language: English"
        color: Theme.accent
        font.family: Theme.uiFont
        font.pixelSize: 13
    }
    Text {
        Layout.fillWidth: true
        text: "Keyboard languages are independent of the shell language. Up to four layouts; the first is the default."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Text {
        text: "Selected: " + root.selected.join(" → ").toUpperCase()
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    SettingRow {
        Layout.fillWidth: true
        valueOverride: root.option
        field: ({
                    key: "keyboardOptions",
                    title: "Language switching shortcut",
                    kind: "choice",
                    labels: ["Super + Space", "Alt + Shift", "Ctrl + Shift", "Caps Lock", "Panel button only"],
                    values: ["grp:win_space_toggle", "grp:alt_shift_toggle", "grp:ctrl_shift_toggle",
                        "grp:caps_toggle", ""]
                })
        onEdited: function (key, value) {
            root.option = value
        }
    }
    ActionButton {
        text: service.busy ? "Applying…" : "Apply keyboard languages"
        enabled: !service.busy && root.selected.length > 0
        onClicked: root.service.apply(root.selected.join(","), root.option)
    }
    Text {
        Layout.fillWidth: true
        text: service.status
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    InputField {
        id: search
        Layout.fillWidth: true
        placeholderText: "Search keyboard languages…"
    }
    Repeater {
        model: root.service.layouts.filter(function (item) {
            return (item.name + " " + item.code).toLowerCase().indexOf(search.text.toLowerCase()) >= 0
        })
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.name
            subtitle: modelData.code.toUpperCase()
            icon: root.selected.indexOf(modelData.code) >= 0 ? "󰄬" : "󰄱"
            active: root.selected.indexOf(modelData.code) >= 0
            onClicked: {
                var list = root.selected.slice(), index = list.indexOf(modelData.code)
                if (index >= 0) {
                    if (list.length > 1)
                        list.splice(index, 1)
                } else if (list.length < 4)
                    list.push(modelData.code)
                root.selected = list
            }
        }
    }
}
