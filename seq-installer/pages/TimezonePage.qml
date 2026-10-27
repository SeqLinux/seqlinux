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
    readonly property var mapZones: {
        const stride = Math.max(1, Math.ceil(filteredZones.length / 75))
        return filteredZones.filter(function (item, index) {
            return item.region !== "Etc" && (index % stride === 0 || item.id === root.controller.timezone)
        })
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 180
        color: "#0c1424"
        radius: 10
        border.color: InstallerTheme.border
        Item {
            id: map
            width: Math.min(parent.width - 24, (parent.height - 24) * 2)
            height: width / 2
            anchors.centerIn: parent
            Image {
                anchors.fill: parent
                source: "../assets/world.svg"
            }
            Repeater {
                model: root.mapZones
                Rectangle {
                    id: marker
                    required property var modelData
                    property bool selected: root.controller.timezone === modelData.id
                    x: (modelData.lon + 180) / 360 * map.width - width / 2
                    y: (90 - modelData.lat) / 180 * map.height - height / 2
                    width: selected ? 11 : 4
                    height: width
                    radius: width / 2
                    color: selected ? InstallerTheme.accent : "#65769b"
                    border.color: selected ? "#e1dfff" : "#8794b0"
                    z: selected ? 2 : 1
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: marker.selected ? -3 : -1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.controller.timezone = marker.modelData.id
                    }
                    Text {
                        visible: marker.selected
                        x: 13
                        y: -4
                        text: marker.modelData.city
                        color: InstallerTheme.text
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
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
        text: !root.controller.isPreview
              ? "This timezone applies to the installed system, not the temporary installer environment." :
                root.filteredZones.length ? root.controller.t(
                                                "Preview only. The clock and timezone on this laptop stay unchanged.",
                                                "Предпросмотр: часы и часовой пояс ноутбука не изменяются.") :
                                            root.controller.t(
                                                "No matches. Clear the search or choose another region; your selection has not changed.",
                                                "Нет совпадений. Очистите поиск или смените регион; выбранный пояс не изменён.")
    }
    Connections {
        target: root.controller
        function onClearSecrets() {
            search.clear()
            root.region = ""
        }
    }
}
