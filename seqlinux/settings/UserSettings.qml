pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property var selected: null
    signal authorizationRequested
    signal externalWindowRequested
    spacing: 8
    onVisibleChanged: if (visible)
                          service.refresh()
    Text {
        Layout.fillWidth: true
        text: root.service.data.note || ""
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: 12
    }
    ActionButton {
        text: "Account administration…"
        enabled: !root.service.busy
        onClicked: {
            root.externalWindowRequested()
            root.service.perform("manage", {})
        }
    }
    Text {
        Layout.fillWidth: true
        text: "The installed account editor handles creating users, passwords and administrator privileges with normal polkit authentication. SeqShell never stores credentials or grants passwordless administrative access."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: 11
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: !!root.selected
        InfoRow {
            label: "Username"
            value: root.selected ? root.selected.name : ""
        }
        InfoRow {
            label: "Home"
            value: root.selected ? root.selected.home : ""
        }
        InfoRow {
            label: "Role"
            value: root.selected ? (root.selected.admin ? "Administrator" : "Standard user") : ""
        }
        InputField {
            id: fullName
            Layout.fillWidth: true
            placeholderText: "Display name"
        }
        ActionButton {
            text: "Save display name"
            enabled: !!root.selected && !root.service.busy && fullName.text.trim().length > 0
            onClicked: {
                if (root.service.perform("rename", {
                                             uid: root.selected.uid,
                                             fullName: fullName.text
                                         }))
                    root.authorizationRequested()
            }
        }
    }
    Repeater {
        model: root.service.data.users || []
        MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.fullName || modelData.name
            subtitle: modelData.name + " · UID " + modelData.uid + (modelData.current ? " · current user" :
                                                                                        "") + (modelData.locked
                                                                                               ? " · locked" :
                                                                                                 "")
            icon: "󰀄"
            active: root.selected && root.selected.uid === modelData.uid
            onClicked: {
                root.selected = modelData
                fullName.text = modelData.fullName
            }
        }
    }
}
