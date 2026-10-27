pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../config"

ColumnLayout {
    id: root
    required property var service
    readonly property var modes: ["auto", "gpu", "software"]
    spacing: 12
    onVisibleChanged: if (visible) service.refresh()

    Text {
        Layout.fillWidth: true
        text: "Auto tests accelerated Wayland buffers on vmwgfx virtual GPUs. Software is selected only when the GPU probe fails and the software probe passes. Hyprland keeps its own renderer."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    InfoRow { label: "Active client renderer"; value: root.service.data.effective || "Unknown" }
    InfoRow { label: "Virtualization"; value: root.service.data.virtualization || "Unknown" }
    InfoRow { label: "Graphics driver"; value: (root.service.data.drivers || []).join(", ") || "Unknown" }
    Text {
        Layout.fillWidth: true
        text: root.service.data.reason || ""
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    ComboBox {
        id: selection
        objectName: "rendering-mode"
        Layout.fillWidth: true
        model: ["Auto (recommended)", "GPU", "Software"]
        font.family: Theme.uiFont
        font.pixelSize: 13
        contentItem: Text {
            text: selection.displayText
            font: selection.font
            color: Theme.text
            verticalAlignment: Text.AlignVCenter
            leftPadding: 12
            rightPadding: 30
        }
        background: Rectangle {
            implicitHeight: 40
            color: selection.hovered ? Theme.surfaceHover : Theme.surface
            radius: Theme.radiusMedium
            border.color: selection.activeFocus ? Theme.accent : Theme.border
        }
        delegate: ItemDelegate {
            id: modeDelegate
            required property var modelData
            required property int index
            width: selection.width
            highlighted: selection.highlightedIndex === index
            contentItem: Text {
                text: modeDelegate.modelData
                color: Theme.text
                font: selection.font
            }
            background: Rectangle { color: modeDelegate.highlighted ? Theme.accentSoft : Theme.surface }
        }
        popup: Popup {
            y: selection.height + 4
            width: selection.width
            padding: 4
            implicitHeight: contentItem.implicitHeight + 8
            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: selection.popup.visible ? selection.delegateModel : null
                currentIndex: selection.highlightedIndex
            }
            background: Rectangle { color: Theme.surface; radius: Theme.radiusMedium; border.color: Theme.border }
        }
        currentIndex: Math.max(0, root.modes.indexOf(root.service.data.requested || "auto"))
        enabled: root.service.data.available === true && !root.service.busy
    }
    RowLayout {
        ActionButton {
            objectName: "rendering-save"
            text: "Save mode"
            enabled: selection.enabled
            onClicked: root.service.perform("apply", {mode: root.modes[selection.currentIndex]})
        }
        ActionButton {
            objectName: "rendering-restart"
            text: "Restart SeqShell"
            enabled: selection.enabled
            onClicked: root.service.perform("restart", {})
        }
    }
    Text {
        Layout.fillWidth: true
        text: "Save first, then restart SeqShell. Other running applications keep their renderer until reopened. A forced GPU mode may restore the VM failure. Win + Shift + Q opens a software-rendered recovery terminal even then."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
}
