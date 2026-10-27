pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../models/CatalogSearch.js" as Search

PageFrame {
    id: root
    title: controller.t("Installer language", "Язык установщика")
    subtitle: controller.t("Only the installer interface changes. The installed system stays in English.",
                           "Меняется только интерфейс установщика. Установленная система остаётся на английском.")
    Input {
        id: search
        objectName: "language-search"
        Layout.fillWidth: true
        placeholderText: root.controller.t("Search installer language…", "Поиск языка установщика…")
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        rowSpacing: 10
        columnSpacing: 10
        Repeater {
            model: root.controller.languages.filter(function (item) {
                return Search.matches([item.id, item.name, item.nativeName], search.text)
            })
            ChoiceCard {
                required property var modelData
                objectName: "language-" + modelData.id
                Layout.fillWidth: true
                compact: true
                heading: modelData.nativeName
                description: modelData.name
                symbol: modelData.id.toUpperCase()
                selected: root.controller.language === modelData.id
                onClicked: root.controller.language = modelData.id
            }
        }
    }
    Notice {
        Layout.fillWidth: true
        text: root.controller.t(
                  "System language: English (en_US.UTF-8). Keyboard layouts are independent and can be chosen on the Keyboard page.",
                  "Язык системы: английский (en_US.UTF-8). Раскладки независимы — выберите их на странице клавиатуры.")
    }
    Connections {
        target: root.controller
        function onClearSecrets() {
            search.clear()
        }
    }
}
