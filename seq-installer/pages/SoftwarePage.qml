import QtQuick
import QtQuick.Layouts
import "../components"

PageFrame {
    id: root
    title: controller.t("Additional software", "Дополнительные программы")
    subtitle: controller.t("Selected apps are downloaded during installation. Clear any selection to skip it.",
                           "Выбранные программы скачиваются во время установки. Чтобы пропустить программу, снимите галочку.")

    Repeater {
        model: root.controller.softwareOptions
        Toggle {
            required property var modelData
            Layout.fillWidth: true
            objectName: "software-" + modelData.id
            text: modelData.title
            checked: root.controller.software.includes(modelData.id)
            onToggled: root.controller.toggleSoftware(modelData.id, checked)
        }
    }
}
