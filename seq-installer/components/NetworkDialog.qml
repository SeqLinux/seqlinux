pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// The same view accepts a mock backend in Qt tests; preview never creates a service.
Dialog {
    id: root
    property var backend: null
    required property var controller
    readonly property var state: backend ? backend.state : ({})
    property string selectedId: ""
    readonly property var selected: (state.networks || []).find(row => row.id === selectedId) || null
    readonly property bool needsPassword: !!selected && ["wpa-psk", "sae"].indexOf(selected.security) >= 0
    readonly property bool supported: !!selected && ["open", "owe", "wpa-psk", "sae"].indexOf(selected.security) >= 0
    objectName: "network-dialog"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(650, parent ? parent.width - 40 : 650)
    height: Math.min(650, parent ? parent.height - 40 : 650)
    padding: 22
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    title: controller.t("Network & Wi-Fi", "Сеть и Wi-Fi")
    palette.text: InstallerTheme.text
    palette.windowText: InstallerTheme.text
    header: Text {
        text: root.title
        color: InstallerTheme.text
        font.family: InstallerTheme.font
        font.pixelSize: 20
        font.weight: Font.DemiBold
        padding: 22
        bottomPadding: 8
    }
    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle {
        color: InstallerTheme.background
        radius: 14
        border.color: InstallerTheme.border
    }
    function connectSelected() {
        if (!selected || !supported || !state.available || state.busy)
            return
        const secret = password.text
        password.clear()
        showPassword.checked = false
        backend.connectWifi(selected.id, secret)
    }
    onSelectedIdChanged: password.clear()
    onOpened: {
        if (backend) {
            backend.refresh()
            if (state.hasWifi && state.enabled && !state.busy)
                backend.scan()
        }
    }
    onClosed: {
        password.clear()
        showPassword.checked = false
        selectedId = ""
    }
    contentItem: ColumnLayout {
        spacing: 12
        Notice {
            objectName: "network-connectivity"
            Layout.fillWidth: true
            text: root.state.connectivity === 4 ? "Network connected."
                  : root.state.connectivity === 2 ? "This network requires a captive-portal login. Use another network or a personal hotspot."
                  : root.state.connection ? "Wi-Fi connected, but Internet access has not been confirmed."
                  : root.state.wired ? "Ethernet connected. Internet access has not been confirmed."
                  : "No Internet connection. Connect to Wi-Fi or plug in Ethernet."
        }
        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: (root.state.wired ? "Ethernet connected" : "Ethernet disconnected")
                  + (root.state.connection ? " · Wi-Fi: " + root.state.connection : "")
            color: InstallerTheme.muted
            wrapMode: Text.Wrap
            font.pixelSize: 12
        }
        RowLayout {
            Layout.fillWidth: true
            Toggle {
                objectName: "network-wifi-toggle"
                Layout.fillWidth: true
                text: "Wi-Fi"
                enabled: root.state.available === true && root.state.hasWifi === true && root.state.hardwareEnabled === true && !root.state.busy
                checked: root.state.enabled === true
                onToggled: root.backend.setWifi(checked)
            }
            ActionButton {
                objectName: "network-scan"
                text: root.controller.t("Scan networks", "Найти сети")
                enabled: root.state.available === true && root.state.hasWifi === true && root.state.enabled === true && !root.state.busy
                onClicked: root.backend.scan()
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !root.state.hasWifi || !root.state.hardwareEnabled || !root.state.enabled
            text: !root.state.hasWifi ? "No Wi-Fi adapter detected. Ethernet and USB tethering can still be used."
                  : !root.state.hardwareEnabled ? "Wi-Fi is blocked by the hardware switch or firmware."
                  : "Wi-Fi is turned off."
            textFormat: Text.PlainText
            color: InstallerTheme.muted
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
        ListView {
            id: networks
            objectName: "network-list"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 90
            clip: true
            spacing: 5
            model: root.state.enabled ? (root.state.networks || []) : []
            ScrollBar.vertical: ScrollBar {}
            delegate: ChoiceCard {
                required property var modelData
                width: networks.width
                compact: true
                objectName: "wifi-" + modelData.id
                heading: modelData.name + (modelData.connected ? " · Connected" : "")
                description: modelData.strength + "% · " + modelData.security + " · " + modelData.device
                selected: root.selectedId === modelData.id
                enabled: !root.state.busy
                onClicked: root.selectedId = modelData.id
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !!root.selected && !root.supported
            text: "Enterprise and WEP networks are not supported here. Use a personal hotspot or Ethernet."
            color: InstallerTheme.warning
            wrapMode: Text.Wrap
            font.pixelSize: 12
        }
        Input {
            id: password
            objectName: "wifi-password"
            Layout.fillWidth: true
            visible: root.needsPassword && !root.selected.connected
            enabled: !root.state.busy
            echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            placeholderText: root.controller.t("Wi-Fi password", "Пароль Wi-Fi")
            onAccepted: root.connectSelected()
        }
        Toggle {
            id: showPassword
            objectName: "wifi-show-password"
            Layout.fillWidth: true
            visible: password.visible
            text: root.controller.t("Show password", "Показать пароль")
        }
        Text {
            objectName: "network-status"
            Layout.fillWidth: true
            text: root.state.message || ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        Text {
            Layout.fillWidth: true
            text: "Wi-Fi credentials stay in live-session memory and are not copied into the installed system."
            color: InstallerTheme.subtle
            wrapMode: Text.Wrap
            font.pixelSize: 11
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: root.controller.t("Close", "Закрыть")
                onClicked: root.close()
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                objectName: "wifi-connect"
                primary: true
                text: root.selected && root.selected.connected ? root.controller.t("Disconnect", "Отключиться")
                      : root.state.busy ? root.controller.t("Connecting…", "Подключение…")
                      : root.controller.t("Connect", "Подключиться")
                enabled: root.supported && root.state.available === true && !root.state.busy && root.state.enabled === true
                         && (!root.needsPassword || password.text.length > 0 || root.selected.connected)
                onClicked: {
                    if (root.selected.connected)
                        root.backend.disconnectWifi(root.selected.id)
                    else root.connectSelected()
                }
            }
        }
    }
}
