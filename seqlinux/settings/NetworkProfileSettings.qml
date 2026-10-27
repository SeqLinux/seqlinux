// Stage profile edits; saving and reconnecting are separate user actions.
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property string method: "auto"
    property bool autoDns: true
    property bool autoConnect: true
    property bool confirmReconnect: false
    spacing: 8
    onVisibleChanged: if (visible)
                          service.refresh()
    Connections {
        target: root.service
        function onLoaded() {
            root.method = root.service.method
            address.text = root.service.addresses
            gateway.text = root.service.gateway
            dns.text = root.service.dns
            root.autoDns = root.service.automaticDns
            root.autoConnect = root.service.autoconnect
            root.confirmReconnect = false
        }
    }
    Text {
        text: "Saved connections · IPv4 & DNS"
        Layout.topMargin: 12
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 14
    }
    SettingRow {
        Layout.fillWidth: true
        valueOverride: root.service.selectedUuid
        field: ({
                    key: "profile",
                    title: "Connection profile",
                    kind: "choice",
                    labels: root.service.profiles.map(function (profile) {
                        return profile.name
                    }),
                    values: root.service.profiles.map(function (profile) {
                        return profile.uuid
                    })
                })
        onEdited: function (key, value) {
            var profile = root.service.profiles.find(function (item) {
                return item.uuid === value
            })
            if (profile)
                root.service.select(profile)
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.service.selectedUuid.length > 0
        Text {
            text: root.service.selectedName
            color: Theme.accent
            font.family: Theme.uiFont
            font.pixelSize: 12
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.method
            field: ({
                        key: "ipMethod",
                        title: "IP address assignment",
                        kind: "choice",
                        labels: ["Automatic (DHCP)", "Manual IPv4"],
                        values: ["auto", "manual"]
                    })
            onEdited: function (key, value) {
                root.method = value
            }
        }
        InputField {
            id: address
            Layout.fillWidth: true
            visible: root.method === "manual"
            placeholderText: "IPv4 / prefix · 192.168.1.50/24"
        }
        InputField {
            id: gateway
            Layout.fillWidth: true
            visible: root.method === "manual"
            placeholderText: "Gateway · 192.168.1.1"
        }
        InputField {
            id: dns
            Layout.fillWidth: true
            placeholderText: "DNS servers · 1.1.1.1, 8.8.8.8 (optional)"
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.autoDns
            field: ({
                        key: "autoDns",
                        title: "Also use automatic DNS",
                        kind: "bool"
                    })
            onEdited: function (key, value) {
                root.autoDns = value
            }
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.autoConnect
            field: ({
                        key: "autoConnect",
                        title: "Connect automatically",
                        kind: "bool"
                    })
            onEdited: function (key, value) {
                root.autoConnect = value
            }
        }
        RowLayout {
            ActionButton {
                text: "Save profile"
                enabled: !root.service.busy
                onClicked: root.service.save(root.method, address.text, gateway.text, dns.text, root.autoDns,
                                             root.autoConnect)
            }
            ActionButton {
                text: root.confirmReconnect ? "Confirm reconnect" : "Reconnect"
                enabled: !root.service.busy
                onClicked: {
                    if (root.confirmReconnect) {
                        root.service.reconnect()
                        root.confirmReconnect = false
                    } else
                        root.confirmReconnect = true
                }
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.service.status
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
}
