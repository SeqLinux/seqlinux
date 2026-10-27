// Nearby network browser and connection form; clear password input when hidden.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Networking
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property bool forgetConfirm: false
    spacing: 8
    onVisibleChanged: {
        service.scanning = visible
        if (!visible)
            password.text = ""
    }
    Text {
        text: "Internet: " + root.service.connectivity
        color: Theme.accent
        font.family: Theme.uiFont
        font.pixelSize: 13
    }
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "Wi-Fi"
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 14
        }
        ActionButton {
            text: root.service.wifiEnabled ? "Turn off" : "Turn on"
            enabled: !!root.service.wifiDevice
            onClicked: root.service.setWifi(!root.service.wifiEnabled)
        }
    }
    Text {
        visible: !root.service.wifiDevice
        text: "No Wi-Fi adapter available"
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    Text {
        Layout.fillWidth: true
        text: root.service.status
        visible: text.length > 0
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.service.selectedNetwork !== null
        Text {
            text: root.service.selectedNetwork ? root.service.selectedNetwork.name : ""
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        Text {
            text: root.service.selectedNetwork ? WifiSecurityType.toString(
                                                     root.service.selectedNetwork.security) : ""
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: 11
        }
        InputField {
            id: password
            Layout.fillWidth: true
            visible: root.service.selectedNetwork && !root.service.selectedNetwork.connected &&
                     !root.service.selectedNetwork.known && [WifiSecurityType.Open,
                                                             WifiSecurityType.Owe].indexOf(
                         root.service.selectedNetwork.security) < 0
            placeholderText: "Wi-Fi password"
            echoMode: TextInput.Password
            onAccepted: {
                root.service.connect(text)
                text = ""
            }
        }
        RowLayout {
            ActionButton {
                text: root.service.selectedNetwork && root.service.selectedNetwork.stateChanging
                      ? "Connecting…" : root.service.selectedNetwork
                        && root.service.selectedNetwork.connected ? "Disconnect" : "Connect"
                enabled: root.service.selectedNetwork && !root.service.selectedNetwork.stateChanging
                onClicked: {
                    if (root.service.selectedNetwork.connected)
                        root.service.disconnect()
                    else {
                        root.service.connect(password.text)
                        password.text = ""
                    }
                }
            }
            ActionButton {
                visible: root.service.selectedNetwork && root.service.selectedNetwork.known &&
                         !root.service.selectedNetwork.connected
                text: root.forgetConfirm ? "Confirm forget" : "Forget network"
                onClicked: {
                    if (root.forgetConfirm) {
                        root.service.forget()
                        root.forgetConfirm = false
                    } else
                        root.forgetConfirm = true
                }
            }
        }
    }
    Repeater {
        model: root.service.wifiEnabled ? root.service.networks : []
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.name
            subtitle: (modelData.connected ? "Connected · " : modelData.known ? "Saved · " : "") + Math.round(
                          modelData.signalStrength * 100) + "% · " + WifiSecurityType.toString(
                          modelData.security)
            icon: modelData.connected ? "󰄬" : "󰖩"
            active: root.service.selectedNetwork === modelData
            onClicked: {
                root.service.choose(modelData)
                password.text = ""
                root.forgetConfirm = false
            }
        }
    }
    Text {
        visible: root.service.wifiEnabled && root.service.wifiDevice && root.service.networks.length === 0
        text: "Scanning for nearby networks…"
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    Text {
        text: "Ethernet & interfaces"
        Layout.topMargin: 12
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 14
    }
    Repeater {
        model: root.service.devices
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.name
            subtitle: (modelData.connected ? "Connected" : "Disconnected") + " · " + modelData.address
            icon: "󰈀"
        }
    }
}
