pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"
import "../models/CatalogSearch.js" as Search

PageFrame {
    id: root
    title: controller.t("Where are you?", "Выберите часовой пояс")
    subtitle: controller.t(
                  "Search by city, country or timezone ID. The full geographic IANA catalogue is available.",
                  "Поиск по городу, стране или ID часового пояса. Доступен полный географический каталог IANA.")
    property string region: ""
    readonly property var regions: [""].concat(Array.from(new Set(controller.timezones.map(function (item) {
        return item.region
    }))).sort())
    readonly property var filteredZones: controller.timezones.filter(function (item) {
        return (!root.region || item.region === root.region) && Search.matches([item.id, item.city,
                                                                                item.country,
                                                                                item.countryCode],
                                                                               search.text)
    })
    RowLayout {
        Layout.fillWidth: true
        Select {
            objectName: "timezone-region"
            Layout.preferredWidth: 155
            model: root.regions.map(function (item) {
                return item || root.controller.t("All regions", "Все регионы")
            })
            currentIndex: root.regions.indexOf(root.region)
            onActivated: root.region = root.regions[currentIndex]
        }
        Input {
            id: search
            objectName: "timezone-search"
            Layout.fillWidth: true
            placeholderText: root.controller.t("Search city, country or ID…", "Город, страна или ID…")
        }
    }
    Select {
        objectName: "timezone-results"
        Layout.fillWidth: true
        model: root.filteredZones.map(function (item) {
            return item.id + " · " + item.country
        })
        currentIndex: root.filteredZones.findIndex(function (item) {
            return item.id === root.controller.timezone
        })
        displayText: currentIndex >= 0 ? model[currentIndex] : root.controller.timezone
        enabled: root.filteredZones.length > 0
        onActivated: root.controller.timezone = root.filteredZones[currentIndex].id
    }
    Text {
        objectName: "timezone-count"
        Layout.fillWidth: true
        text: root.filteredZones.length + " / " + root.controller.timezones.length + root.controller.t(" zones · selected: ",
                                                                                                       " поясов · выбран: ")
              + root.controller.timezone
        color: InstallerTheme.muted
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Notice {
        Layout.fillWidth: true
        text: root.filteredZones.length === 0
              ? root.controller.t(
                    "No matches. Clear the search or choose another region; your selection has not changed.",
                    "Нет совпадений. Очистите поиск или смените регион; выбранный пояс не изменён.")
              : root.controller.isPreview
                ? root.controller.t(
                      "Preview only. The clock and timezone on this laptop stay unchanged.",
                      "Предпросмотр: часы и часовой пояс ноутбука не изменяются.")
                : root.controller.t(
                      "This timezone applies to the installed system, not the temporary installer environment.",
                      "Часовой пояс применяется к установленной системе. В установщике время не меняется.")
    }

    Connections {
        target: root.controller
        function onClearSecrets() {
            search.clear()
            root.region = ""
        }
    }
}
