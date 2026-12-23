pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("One last look", "Проверьте настройки")
    subtitle: !controller.isPreview
              ? controller.t("Review your choices before installing SeqLinux.", "Проверьте выбранные настройки перед установкой SeqLinux.") :
                controller.t("Review your choices before running the installation simulation.",
                             "Проверьте выбранные настройки перед имитацией установки.")
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight + 24
        color: InstallerTheme.surface
        radius: 10
        border.color: InstallerTheme.border
        ColumnLayout {
            id: rows
            anchors.fill: parent
            anchors.margins: 12
            spacing: 0
            Repeater {
                model: root.controller.summary
                ColumnLayout {
                    id: summaryRow
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 0

                    Rectangle {
                        visible: summaryRow.index > 0
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: InstallerTheme.border
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: root.compact ? 4 : 5
                        Layout.bottomMargin: root.compact ? 4 : 5
                        spacing: 13
                        Text {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: Math.min(174, rows.width * 0.38)
                            Layout.maximumWidth: Layout.preferredWidth
                            text: summaryRow.modelData.label
                            color: InstallerTheme.muted
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                        Text {
                            Layout.alignment: Qt.AlignTop
                            Layout.fillWidth: true
                            objectName: "summary-value-" + summaryRow.index
                            textFormat: Text.PlainText
                            text: summaryRow.modelData.value
                            color: InstallerTheme.text
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }
    Text {
        Layout.fillWidth: true
        visible: !root.controller.isPreview
        textFormat: Text.PlainText
        text: (root.controller.installationMode === "preserve"
              ? root.controller.t("Create new partitions only in the selected unallocated region on:", "Создать новые разделы только в выбранном нераспределённом месте на:")
              : root.controller.t("All data will be erased from:",
                                "Все данные будут удалены с:")
              )
              + " " + (root.controller.selectedDisk ? root.controller.selectedDisk.path : "")
        color: InstallerTheme.text
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    Toggle {
        objectName: "review-confirmation"
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? root.controller.installationMode === "preserve"
                ? root.controller.t("I have backed up my files and confirm creating SeqLinux partitions only in the selected unallocated space.", "Я сохранил копии файлов и подтверждаю создание разделов SeqLinux только в выбранном нераспределённом месте.")
                : root.controller.t("I have backed up my files and confirm erasing the entire selected disk.",
                                  "Я сохранил копии файлов и подтверждаю полное удаление выбранного диска.") : root.controller.t(
                    "I understand this is a simulation: no system will be installed.",
                    "Я понимаю: это имитация, система установлена не будет.")
        checked: root.controller.reviewConfirmed
        onToggled: root.controller.reviewConfirmed = checked
    }
    Notice {
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? root.controller.installationMode === "preserve"
                ? root.controller.t("Existing partitions are preserved. SeqLinux gets its own EFI partition. GRUB adds detected Windows boot managers without writing to their EFI partitions. Save your BitLocker recovery key.", "Существующие разделы сохраняются. SeqLinux получает свой EFI-раздел. GRUB добавляет найденные загрузчики Windows, не записывая в их EFI-разделы. Сохраните ключ восстановления BitLocker.")
                : root.controller.t("All existing partitions and operating systems on this disk will be deleted. This is not a dual-boot installation.",
                                  "Все существующие разделы и системы на этом диске будут удалены. Это не установка рядом с другой системой.") :
                root.controller.t(
                    "The real installation engine is not connected. Passwords never appear in this summary or any saved configuration.",
                    "Настоящий установочный движок не подключён. Пароли не попадают в итоговый план или сохранённые настройки.")
    }
}
