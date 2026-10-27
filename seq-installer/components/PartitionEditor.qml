pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../theme"

ColumnLayout {
    id: root
    required property var controller
    spacing: 8
    RowLayout {
        Layout.fillWidth: true
        Text { Layout.fillWidth: true; text: "Mount point"; color: InstallerTheme.muted; font.pixelSize: 11 }
        Text { Layout.preferredWidth: 62; text: "Format"; color: InstallerTheme.muted; font.pixelSize: 11 }
        Text { Layout.preferredWidth: 126; text: "Size (MiB)"; color: InstallerTheme.muted; font.pixelSize: 11 }
        Item { Layout.preferredWidth: 76 }
    }
    Repeater {
        model: root.controller.partitionDraft
        RowLayout {
            id: row
            required property int index
            required property string mountpoint
            required property string filesystem
            required property real sizeMiB
            Layout.fillWidth: true
            Select {
                Layout.fillWidth: true
                Layout.minimumWidth: 100
                model: row.index < 2 ? [row.mountpoint] : ["/home", "/var", "/srv", "/opt"]
                currentIndex: row.index < 2 ? 0 : model.indexOf(row.mountpoint)
                enabled: row.index >= 2
                onActivated: root.controller.updatePartition(row.index, "mountpoint", currentText)
            }
            Text { Layout.preferredWidth: 62; text: row.filesystem; color: InstallerTheme.muted; font.pixelSize: 11 }
            Input {
                objectName: "partition-size-" + row.index
                Layout.preferredWidth: 126
                text: String(row.sizeMiB)
                validator: IntValidator { bottom: 0; top: 2147483647 }
                onEditingFinished: root.controller.updatePartition(row.index, "sizeMiB", text === "" ? -1 : Number(text))
                Accessible.name: row.mountpoint + " size in MiB"
            }
            ActionButton {
                Layout.preferredWidth: 76
                enabled: row.index >= 2
                text: root.controller.t("Remove", "Убрать")
                onClicked: root.controller.removePartition(row.index)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            objectName: "add-partition"
            text: root.controller.t("Add partition", "Добавить раздел")
            enabled: root.controller.partitionDraft.count < 6
            onClicked: root.controller.addPartition()
        }
        Text {
            Layout.fillWidth: true
            text: root.controller.t("0 = all remaining space (last partition only)", "0 = всё оставшееся место (только последний раздел)")
            color: InstallerTheme.muted
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }
}
