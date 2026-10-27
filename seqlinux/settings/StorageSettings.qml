pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    property string selectedPath: ""
    property bool unmountConfirm: false
    signal authorizationRequested
    signal externalWindowRequested
    readonly property var selected: (service.data.devices || []).find(function (device) {
        return device.path === root.selectedPath
    }) || null
    spacing: 8
    function size(bytes) {
        return (Number(bytes) / 1073741824).toFixed(1) + " GiB"
    }
    onVisibleChanged: if (visible)
                          service.refresh()
    Text {
        Layout.fillWidth: true
        text: "Browse disks and filesystems. System mounts are protected; no formatting, repartitioning or forced unmount operations are offered."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: 12
    }
    ActionButton {
        text: "Refresh disks"
        enabled: !root.service.busy
        onClicked: root.service.refresh()
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: !!root.selected
        InfoRow {
            label: "Device"
            value: root.selected ? root.selected.path : ""
        }
        InfoRow {
            label: "Filesystem"
            value: root.selected ? (root.selected.fstype || "No filesystem") : ""
        }
        InfoRow {
            label: "Mount points"
            value: root.selected ? root.selected.mountpoints.join(", ") : ""
        }
        InfoRow {
            label: "Usage"
            value: root.selected && root.selected.total ? root.size(root.selected.used) + " / " + root.size(
                                                              root.selected.total) :
                                                          "Not mounted / unavailable"
        }
        InfoRow {
            label: "UUID"
            value: root.selected ? (root.selected.uuid || "") : ""
        }
        RowLayout {
            ActionButton {
                text: "Mount"
                enabled: root.selected && root.selected.canMount && !root.service.busy
                onClicked: {
                    if (root.service.perform("mount", {
                                                 path: root.selectedPath
                                             }))
                        root.authorizationRequested()
                }
            }
            ActionButton {
                text: root.unmountConfirm ? "Confirm unmount" : "Unmount"
                enabled: root.selected && root.selected.canUnmount && !root.service.busy
                onClicked: {
                    if (root.unmountConfirm) {
                        if (root.service.perform("unmount", {
                                                     path: root.selectedPath
                                                 }))
                            root.authorizationRequested()
                        root.unmountConfirm = false
                    } else
                        root.unmountConfirm = true
                }
            }
            ActionButton {
                text: "Open"
                enabled: root.selected && root.selected.mountpoints.length > 0 && root.selected.fstype
                         !== "swap"
                onClicked: {
                    root.externalWindowRequested()
                    root.service.perform("open", {
                                             path: root.selectedPath
                                         })
                }
            }
        }
    }
    Repeater {
        model: root.service.data.devices || []
        MenuAction {
            required property var modelData
            Layout.fillWidth: true
            Layout.leftMargin: modelData.depth * 18
            title: modelData.model || modelData.label || modelData.name
            subtitle: modelData.path + " · " + root.size(modelData.size) + " · " + (modelData.fstype
                                                                                    || modelData.type) + (
                          modelData.protected ? " · system / protected" : "")
            icon: "󰋊"
            active: root.selectedPath === modelData.path
            onClicked: {
                root.selectedPath = modelData.path
                root.unmountConfirm = false
            }
        }
    }
}
