import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("Install SeqLinux", "Установка SeqLinux")
    subtitle: controller.t("Choose your language, keyboard, disk and desktop.",
                           "Выберите язык, раскладку, диск и рабочий стол.")
    BrandBanner {
        Layout.fillWidth: true
    }
    Notice {
        Layout.fillWidth: true
        text: !root.controller.isPreview ? root.controller.backend.message : root.controller.t(
                                               "Safe preview: all drives are simulated. No partitions, settings or files on this computer will be changed.",
                                               "Безопасный прототип: все диски вымышленные. Разделы, настройки и файлы этого компьютера не изменяются.")
    }
    ActionButton {
        visible: !root.controller.isPreview
        text: root.controller.t("Check again", "Проверить снова")
        onClicked: root.controller.backend.refresh()
    }
}
