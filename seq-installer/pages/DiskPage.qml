pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("Choose a destination", "Выберите диск")
    subtitle: controller.t("Select the disk and review the new partition layout.", "Выберите диск и проверьте новую разметку.")
    ActionButton {
        visible: !root.controller.isPreview
        text: root.controller.t("Refresh disks", "Обновить список дисков")
        onClicked: root.controller.backend.refresh()
    }
    Repeater {
        model: root.controller.disks
        ChoiceCard {
            required property var modelData
            objectName: modelData.id
            Layout.fillWidth: true
            compact: true
            heading: modelData.title + (modelData.source ? " · protected" : "")
            description: modelData.detail
            enabled: !modelData.source
            selected: root.controller.diskId === modelData.id
            onClicked: root.controller.chooseDisk(modelData.id)
        }
    }
    ColumnLayout {
        visible: !!root.controller.selectedDisk
        Layout.fillWidth: true
        spacing: 12
        ColumnLayout {
            visible: root.controller.installationMode === "preserve"
            Layout.fillWidth: true
            Text {
                text: root.controller.t("Choose unallocated space — existing partitions stay intact", "Выберите нераспределённое место — существующие разделы сохраняются")
                color: InstallerTheme.text
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Repeater {
                model: root.controller.freeSpaces
                ChoiceCard {
                    required property var modelData
                    objectName: "space-" + modelData.id
                    Layout.fillWidth: true
                    compact: true
                    heading: modelData.title
                    description: "New SeqLinux EFI + ext4 root; everything outside this region is preserved."
                    selected: root.controller.spaceId === modelData.id
                    onClicked: root.controller.spaceId = modelData.id
                }
            }
            Text {
                visible: root.controller.freeSpaces.length === 0
                Layout.fillWidth: true
                text: (root.controller.selectedDisk ? root.controller.selectedDisk.preserveReason || "" : "") + "\nNo suitable unallocated space. Shrink the desired volume in Windows Disk Management, then leave the freed space unformatted."
                color: InstallerTheme.muted
                wrapMode: Text.Wrap
            }
        }
        Row {
            id: chart
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            Repeater {
                model: root.controller.partitionPlan.valid ? root.controller.partitionPlan.rows : []
                Rectangle {
                    required property var modelData
                    required property int index
                    width: chart.width * modelData.sizeMiB / (root.controller.installationMode === "preserve" && root.controller.selectedSpace ? root.controller.selectedSpace.sizeMiB : root.controller.selectedDisk.size * 1024)
                    height: 22
                    color: ["#6977a9", "#7771ed", "#4fa79a", "#bd9562", "#9b70b8", "#5983a5"][index]
                }
            }
            Rectangle {
                width: chart.width * root.controller.partitionPlan.freeMiB / Math.max(1, root.controller.selectedDisk ? root.controller.selectedDisk.size * 1024 : 1)
                height: 22
                color: InstallerTheme.border
            }
        }
        PartitionEditor {
            Layout.fillWidth: true
            visible: root.controller.installationMode === "manual"
            controller: root.controller
        }
        Text {
            Layout.fillWidth: true
            visible: root.controller.partitionPlan.valid
            text: root.controller.layoutName + (root.controller.partitionPlan.freeMiB > 1
                  ? "\nUnallocated · " + (root.controller.partitionPlan.freeMiB / 1024).toFixed(2) + " GiB" : "")
            color: InstallerTheme.muted
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        Notice {
            objectName: "partition-error"
            Layout.fillWidth: true
            visible: !root.controller.partitionPlan.valid
            warning: true
            text: root.controller.partitionPlan.error
        }
    }
    Notice {
        Layout.fillWidth: true
        text: root.controller.isPreview
              ? "Preview: disks are simulated; no disk operations are performed."
              : root.controller.installationMode === "preserve"
                ? root.controller.t("Only the selected unallocated region is used. Existing Windows, recovery, data and EFI partitions are not formatted or resized.", "Используется только выбранное нераспределённое место. Разделы Windows, восстановления, данных и EFI не форматируются и не изменяют размер.")
                : root.controller.t("The entire selected disk will be erased. Installer media and disks in use are protected. Unmount other disks before refreshing the list.",
                                  "Выбранный диск будет полностью удалён. Установочный носитель и занятые диски защищены. Перед обновлением списка отключите точки монтирования других дисков.")
    }
}
