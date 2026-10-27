import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("How would you like to install?", "Выберите тип установки")
    subtitle: controller.t("Choose your disk layout and bootloader.", "Выберите разметку диска и загрузчик.")
    Text {
        Layout.fillWidth: true
        text: "Graphics driver: " + (((root.controller.backend.hardware || {}).graphics || {}).driver || "Checking…")
        visible: !root.controller.isPreview
        color: InstallerTheme.muted
        font.pixelSize: 12
    }
    ChoiceCard {
        objectName: "mode-preserve"
        Layout.fillWidth: true
        compact: true
        heading: root.controller.t("Keep existing partitions / Windows", "Сохранить разделы / Windows")
        description: root.controller.t("Install only in unallocated space. No resizing or formatting of existing partitions.", "Установить только в нераспределённое место. Без изменения размеров и форматирования существующих разделов.")
        selected: root.controller.installationMode === "preserve"
        onClicked: root.controller.installationMode = "preserve"
    }
    ChoiceCard {
        objectName: "mode-automatic"
        Layout.fillWidth: true
        compact: true
        heading: root.controller.t("Erase entire disk — automatic layout", "Стереть весь диск — автоматически")
        description: root.controller.t("EFI and system partitions. Use the full disk.", "EFI и системный раздел. Использовать весь диск.")
        selected: root.controller.installationMode === "erase"
        onClicked: root.controller.installationMode = "erase"
    }
    ChoiceCard {
        objectName: "mode-manual"
        Layout.fillWidth: true
        compact: true
        heading: root.controller.t("Erase entire disk — custom layout", "Стереть весь диск — своя разметка")
        description: root.controller.t("Set partition sizes and keep /home on its own partition.", "Задайте размеры разделов и выделите отдельный /home.")
        selected: root.controller.installationMode === "manual"
        onClicked: root.controller.installationMode = "manual"
    }
    Text {
        text: root.controller.t("Bootloader", "Загрузчик")
        color: InstallerTheme.text
        font.pixelSize: 17
        Layout.topMargin: 10
    }
    Select {
        objectName: "bootloader-choice"
        enabled: root.controller.installationMode !== "preserve"
        Layout.fillWidth: true
        model: ["systemd-boot", "GRUB"]
        currentIndex: root.controller.bootloader === "grub" ? 1 : 0
        onActivated: root.controller.bootloader = currentIndex === 1 ? "grub" : "systemd-boot"
    }
    Text {
        Layout.fillWidth: true
        visible: root.controller.installationMode === "preserve"
        text: root.controller.t("GRUB uses a new SeqLinux EFI partition and can launch Windows from another disk. Back up files and your BitLocker recovery key before changing boot settings. Create unallocated space in Windows first; leave it unformatted.", "GRUB использует новый EFI-раздел SeqLinux и запускает Windows с другого диска. Сохраните файлы и ключ восстановления BitLocker до изменения загрузки. Заранее освободите место в Windows и оставьте его неформатированным.")
        color: InstallerTheme.muted
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    Text {
        Layout.fillWidth: true
        text: root.controller.bootloader === "grub"
              ? root.controller.t("GRUB provides a traditional boot menu with advanced boot options.", "GRUB — классическое меню с расширенными параметрами загрузки.")
              : root.controller.t("A compact UEFI boot menu. Recommended for a straightforward setup.", "Простое компактное меню UEFI. Рекомендуется для обычной установки.")
        color: InstallerTheme.muted
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
}
