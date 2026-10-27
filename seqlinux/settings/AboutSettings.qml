import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    signal externalWindowRequested
    readonly property var info: service.data
    readonly property var conf: info.conf || {}
    spacing: 12
    onVisibleChanged: if (visible)
                          service.refresh()

    RowLayout {
        SeqLogo {
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
        }
        ColumnLayout {
            Text {
                text: root.conf.shell || "SeqShell"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 24
            }
            Text {
                text: (root.conf.shellVersion || "") + " · " + (root.conf.channel || "")
                color: Theme.accent
                font.family: Theme.uiFont
                font.pixelSize: 12
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.conf.description || ""
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    InfoRow {
        label: "Desktop"
        value: root.conf.desktop || ""
    }
    InfoRow {
        label: "Host OS"
        value: root.info.os || ""
    }
    InfoRow {
        label: "Kernel"
        value: root.info.kernel || ""
    }
    InfoRow {
        label: "OS version / build"
        value: [root.info.osVersion || "", root.info.osBuild || ""].filter(value => value.length > 0).join(" · ")
    }
    InfoRow {
        label: "Device"
        value: root.info.model || ""
    }
    InfoRow {
        label: "CPU"
        value: root.info.cpu || ""
    }
    InfoRow {
        label: "Memory"
        value: root.info.memoryGiB ? root.info.memoryGiB + " GiB" : ""
    }
    InfoRow {
        label: "Hostname"
        value: root.info.hostname || ""
    }
    InfoRow {
        label: "Session"
        value: (root.info.desktop || "") + " · " + (root.info.sessionType || "")
    }
    InfoRow {
        label: "Quickshell"
        value: root.info.runtimeVersion || ""
    }
    Text {
        Layout.fillWidth: true
        text: "Quickshell provides the QML runtime and native desktop APIs. SeqShell is the SeqLinux interface built on top of it; Hyprland remains the compositor."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    ActionButton {
        text: "Quickshell website"
        onClicked: {
            root.externalWindowRequested()
            Qt.openUrlExternally(root.conf.runtimeWebsite || "https://quickshell.org")
        }
    }
}
