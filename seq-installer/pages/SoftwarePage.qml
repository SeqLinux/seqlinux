import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    property int activeCategory: 0
    readonly property var categories: controller.softwareCategories
    readonly property var currentCategory: categories[activeCategory] || categories[0]

    title: controller.t("Additional software", "Дополнительные программы")
    subtitle: controller.t("Selected apps are downloaded during installation. Clear any selection to skip it.",
                           "Выбранные программы скачиваются во время установки. Чтобы пропустить программу, снимите галочку.")

    RowLayout {
        Layout.fillWidth: true
        spacing: 16

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: 4
            Repeater {
                model: root.categories
                ActionButton {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    objectName: "software-category-" + index
                    implicitHeight: 32
                    text: modelData.title
                    primary: root.currentCategory === modelData
                    onClicked: root.activeCategory = index
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Repeater {
                model: root.currentCategory ? root.currentCategory.apps : []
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
    }

    Text {
        Layout.fillWidth: true
        color: InstallerTheme.muted
        font.family: InstallerTheme.font
        wrapMode: Text.Wrap
        text: root.controller.t("Selected apps", "Выбранные программы") + " · "
              + (root.controller.selectedSoftware.map(option => option.title).join(", ")
                 || root.controller.t("None", "Нет"))
    }
}
