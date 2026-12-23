pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"
import "../models/CatalogSearch.js" as Search

PageFrame {
    id: root
    title: controller.t("Make every key feel right", "Настройте клавиатуру")
    subtitle: controller.t(
                  "Choose primary and optional secondary layouts. The current system layout stays unchanged.",
                  "Выберите основную и дополнительную раскладки. Текущая раскладка системы не изменяется.")
    readonly property var filteredLayouts: controller.keyboards.filter(function (item) {
        return Search.matches([item.id, item.name].concat(item.languages || []), search.text)
    })
    readonly property int keySize: compact ? 24 : 31
    readonly property var keys: {
        const diagrams = {
            us: ["Q W E R T Y U I O P", "A S D F G H J K L", "Z X C V B N M"],
            ru: ["Й Ц У К Е Н Г Ш Щ З Х Ъ", "Ф Ы В А П Р О Л Д Ж Э", "Я Ч С М И Т Ь Б Ю"],
            de: ["Q W E R T Z U I O P Ü", "A S D F G H J K L Ö Ä", "Y X C V B N M"],
            fr: ["A Z E R T Y U I O P", "Q S D F G H J K L M", "W X C V B N"],
            es: ["Q W E R T Y U I O P", "A S D F G H J K L Ñ", "Z X C V B N M"]
        }
        return diagrams[controller.primaryKeyboard] || []
    }
    Input {
        id: search
        objectName: "keyboard-search"
        Layout.fillWidth: true
        placeholderText: root.controller.t("Search keyboard language or layout code…",
                                           "Поиск языка клавиатуры или кода раскладки…")
    }
    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            Text {
                text: root.controller.t("Primary layout", "Основная раскладка")
                color: InstallerTheme.muted
                font.pixelSize: 11
            }
            Select {
                objectName: "primary-keyboard"
                Layout.fillWidth: true
                model: root.filteredLayouts.map(function (item) {
                    return item.name + " · " + item.id
                })
                currentIndex: root.filteredLayouts.findIndex(function (item) {
                    return item.id === root.controller.primaryKeyboard
                })
                displayText: root.controller.keyboardName(root.controller.primaryKeyboard)
                enabled: root.filteredLayouts.length > 0
                onActivated: root.controller.primaryKeyboard = root.filteredLayouts[currentIndex].id
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Text {
                text: root.controller.t("Secondary layout", "Дополнительная раскладка")
                color: InstallerTheme.muted
                font.pixelSize: 11
            }
            Select {
                objectName: "secondary-keyboard"
                Layout.fillWidth: true
                property var options: [
                    {
                        id: "",
                        name: root.controller.t("None", "Нет")
                    }
                ].concat(root.filteredLayouts.filter(function (item) {
                    return item.id !== root.controller.primaryKeyboard
                }))
                model: options.map(function (item) {
                    return item.name
                })
                currentIndex: options.findIndex(function (item) {
                    return item.id === root.controller.secondaryKeyboard
                })
                displayText: root.controller.secondaryKeyboard ? root.controller.keyboardName(
                                                                     root.controller.secondaryKeyboard) :
                                                                 root.controller.t("None", "Нет")
                onActivated: root.controller.secondaryKeyboard = options[currentIndex].id
            }
        }
    }
    Text {
        text: root.filteredLayouts.length + " / " + root.controller.keyboards.length + root.controller.t(" keyboard layouts",
                                                                                                         " раскладок клавиатуры")
        color: InstallerTheme.muted
        font.pixelSize: 11
    }
    Rectangle {
        visible: root.keys.length > 0
        Layout.fillWidth: true
        implicitHeight: keyDiagram.implicitHeight + (root.compact ? 16 : 24)
        color: InstallerTheme.background
        radius: 10
        border.color: InstallerTheme.border
        Column {
            id: keyDiagram
            anchors.centerIn: parent
            spacing: root.compact ? 4 : 6
            Repeater {
                model: root.keys
                Row {
                    id: keyRow
                    required property string modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 5
                    Repeater {
                        model: keyRow.modelData.split(" ")
                        Rectangle {
                            required property string modelData
                            width: root.keySize
                            height: root.keySize
                            radius: 5
                            color: InstallerTheme.surface
                            border.color: InstallerTheme.border
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: InstallerTheme.text
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 190
                height: root.compact ? 17 : 23
                radius: 5
                color: InstallerTheme.surface
                border.color: InstallerTheme.border
            }
        }
    }
    Notice {
        visible: root.keys.length === 0
        Layout.fillWidth: true
        text: root.controller.t("This layout is selectable, but its diagram is not included in the prototype.",
                                "Раскладку можно выбрать; её схема пока не добавлена в прототип.")
    }
    Input {
        id: testInput
        Layout.fillWidth: true
        placeholderText: root.controller.t("Type here to test your current keyboard…",
                                           "Проверьте текущую раскладку здесь…")
        maximumLength: 200
    }
    Text {
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? "Selected layouts apply to the installed graphical desktop. The early-boot console uses US. Typing here uses the installer's current layout." :
                root.controller.t(
                    "The diagram previews the selected layout; typing uses the laptop’s current layout.",
                    "Схема показывает выбранную раскладку; ввод использует текущую раскладку ноутбука.")
        color: InstallerTheme.muted
        font.pixelSize: 10
        wrapMode: Text.Wrap
    }
    Connections {
        target: root.controller
        function onClearSecrets() {
            testInput.clear()
            search.clear()
        }
    }
}
