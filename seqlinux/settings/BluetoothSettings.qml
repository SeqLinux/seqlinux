pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property string selectedPath: ""
    property bool forgetConfirm: false
    readonly property var selected: service.visibleDevices.find(function (item) {
        return item.path === root.selectedPath
    }) || null
    spacing: 8
    onVisibleChanged: if (!visible)
                          service.stopScanning()
    onSelectedPathChanged: forgetConfirm = false
    Text {
        Layout.fillWidth: true
        text: !root.service.ready ? root.service.status : !root.service.available
                                    ? "Bluetooth service is unavailable" : !root.service.adapter
                                      ? "No Bluetooth adapter detected" : root.service.adapter.powered
                                        ? "Connect your headphones, mouse, keyboard or phone." :
                                          "Bluetooth is off"
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    ActionButton {
        visible: !root.service.ready
        text: "Retry Bluetooth"
        onClicked: root.service.restart()
    }
    SettingRow {
        visible: root.service.adapters.length > 1
        Layout.fillWidth: true
        valueOverride: root.service.adapter ? root.service.adapter.path : ""
        field: ({
                    key: "adapter",
                    title: "Bluetooth adapter",
                    kind: "choice",
                    labels: root.service.adapters.map(function (item) {
                        return item.name
                    }),
                    values: root.service.adapters.map(function (item) {
                        return item.path
                    })
                })
        onEdited: function (key, value) {
            root.service.chooseAdapter(value)
        }
    }
    SettingRow {
        visible: !!root.service.adapter
        Layout.fillWidth: true
        enabled: root.service.ready && root.service.adapter && !root.service.busy(root.service.adapter.path)
        valueOverride: root.service.adapter ? root.service.adapter.powered : false
        backendOwned: true
        field: ({
                    key: "powered",
                    title: "Bluetooth",
                    kind: "bool",
                    description: root.service.adapter ? root.service.adapter.name : ""
                })
        onEdited: function (key, value) {
            root.service.request("power", {
                                     path: root.service.adapter.path,
                                     value: value
                                 })
        }
    }
    RowLayout {
        ActionButton {
            text: root.service.adapter && root.service.adapter.discovering ? "Stop searching" : "Find devices"
            enabled: root.service.ready && root.service.adapter && root.service.adapter.powered &&
                     !root.service.busy(root.service.adapter.path)
            onClicked: root.service.request(root.service.adapter.discovering ? "stop_scan" : "scan", {
                                                path: root.service.adapter.path
                                            })
        }
        Text {
            visible: root.service.adapter && root.service.adapter.discovering
            text: "Searching · stops after 45 seconds"
            color: Theme.accent
            font.pixelSize: 10
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }
    Text {
        Layout.fillWidth: true
        visible: root.service.status.length > 0 && root.service.ready
        text: root.service.status
        color: root.service.failed ? Theme.critical : Theme.textMuted
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    ColumnLayout {
        visible: !!root.selected
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: root.selected ? root.selected.name : ""
            color: Theme.text
            font.pixelSize: 16
            wrapMode: Text.Wrap
        }
        Text {
            text: root.selected ? root.selected.address : ""
            color: Theme.textMuted
            font.pixelSize: 11
        }
        RowLayout {
            ActionButton {
                text: root.selected && root.service.pairing(root.selected.path) ? "Pairing…" : root.selected
                                                                                  && root.selected.connected
                                                                                  ? "Disconnect" :
                                                                                    root.selected
                                                                                    && root.selected.paired
                                                                                    ? "Connect" : "Pair"
                enabled: root.selected && root.service.adapter && root.service.adapter.powered &&
                         !root.selected.blocked && !root.service.busy(root.selected.path) && (
                             root.selected.paired || root.service.agentReady)
                onClicked: root.service.request(root.selected.connected ? "disconnect" : root.selected.paired
                                                                          ? "connect" : "pair", {
                                                    path: root.selected.path
                                                })
            }
            ActionButton {
                visible: root.selected && root.service.pairing(root.selected.path)
                text: "Cancel pairing"
                onClicked: root.service.request("cancel", {})
            }
            ActionButton {
                visible: root.selected && root.selected.paired
                text: root.forgetConfirm ? "Confirm forget" : "Forget…"
                enabled: root.selected && !root.service.busy(root.selected.path)
                onClicked: {
                    if (root.forgetConfirm) {
                        root.service.request("forget", {
                                                 path: root.selected.path
                                             })
                        root.forgetConfirm = false
                    } else
                        root.forgetConfirm = true
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: root.selected && root.selected.paired
            valueOverride: root.selected ? root.selected.trusted : false
            backendOwned: true
            field: ({
                        key: "trusted",
                        title: "Allow automatic reconnect",
                        kind: "bool"
                    })
            onEdited: function (key, value) {
                root.service.request("trust", {
                                         path: root.selected.path,
                                         value: value
                                     })
            }
        }
        ActionButton {
            visible: root.selected && root.selected.blocked
            text: "Unblock device"
            onClicked: root.service.request("block", {
                                                path: root.selected.path,
                                                value: false
                                            })
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.service.visibleDevices.length ? "Devices · select to manage" : root.service.adapter
                                                   && root.service.adapter.discovering
                                                   ? "Looking for nearby devices…" :
                                                     "No devices yet. Put your device in pairing mode, then choose Find devices."
        color: Theme.textMuted
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Repeater {
        model: root.service.visibleDevices
        MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.name
            subtitle: (root.service.busy(modelData.path) ? "Working…" : modelData.connected ? "Connected" :
                                                                                              modelData.paired
                                                                                              ? "Paired" :
                                                                                                "Available")
                      + (modelData.battery !== null ? " · " + modelData.battery + "%" : "") + (
                          modelData.blocked ? " · blocked" : "")
            icon: /audio|headset/.test(modelData.icon) ? "󰋋" : /keyboard/.test(modelData.icon) ? "󰌌" :
                                                                                                 /mouse/.test(
                                                                                                     modelData.icon)
                                                                                                 ? "󰍽" :
                                                                                                   /phone/.test(
                                                                                                       modelData.icon)
                                                                                                   ? "󰏲" : "󰂯"
            active: root.selectedPath === modelData.path
            onClicked: root.selectedPath = modelData.path
        }
    }
}
