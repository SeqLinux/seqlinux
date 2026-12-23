import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    property int activeCategory: 0
    readonly property var categories: controller.softwareCategories
    readonly property int categoryIndex: activeCategory < categories.length ? activeCategory : 0
    readonly property var currentCategory: categories[categoryIndex]
    readonly property var selected: controller.selectedSoftware
    readonly property var appDetails: ({
        firefox: ["Fx", "#f7a16e", "Web browser", "Веб-браузер"],
        chromium: ["Ch", "#92bcff", "Web browser", "Веб-браузер"],
        thunderbird: ["Tb", "#8cc9ff", "Email and calendar", "Почта и календарь"],
        "libreoffice-still": ["Lo", "#a9e49f", "Documents and spreadsheets", "Документы и таблицы"],
        okular: ["Ok", "#a6dccd", "PDF and document viewer", "Просмотр PDF и документов"],
        vlc: ["Vl", "#ffba78", "Media player", "Медиаплеер"],
        haruna: ["Ha", "#e7b5fb", "Video player", "Видеоплеер"],
        "obs-studio": ["Ob", "#c5d3d9", "Recording and streaming", "Запись экрана и стриминг"],
        audacity: ["Au", "#a9bbff", "Audio editor", "Аудиоредактор"],
        kdenlive: ["Kd", "#8cc9ff", "Video editor", "Видеоредактор"],
        gimp: ["Gi", "#d9c6a9", "Image editor", "Редактор изображений"],
        krita: ["Kr", "#f2a4d2", "Digital painting", "Цифровое рисование"],
        inkscape: ["In", "#d1d6db", "Vector graphics", "Векторная графика"],
        "telegram-desktop": ["Tg", "#8ed9f8", "Messaging", "Сообщения"],
        discord: ["Di", "#b4adff", "Text and voice chat", "Текстовый и голосовой чат"],
        code: ["Co", "#86c9ff", "Code editor", "Редактор кода"],
        git: ["Gt", "#ffa88b", "Version control", "Управление версиями"],
        kate: ["Ka", "#c9b9ff", "Text editor", "Текстовый редактор"],
        dolphin: ["Do", "#91ceff", "File manager", "Файловый менеджер"],
        ark: ["Ar", "#e9c585", "Archive manager", "Архиватор"],
        keepassxc: ["Kp", "#b7df8c", "Password manager", "Менеджер паролей"],
        filelight: ["Fl", "#f3ca84", "Disk usage viewer", "Просмотр занятого места"]
    })

    title: controller.t("Additional software", "Дополнительные программы")
    subtitle: controller.t("Choose apps to download during installation.",
                           "Выберите приложения, которые нужно скачать при установке.")

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 174
            Layout.fillHeight: true
            implicitHeight: categoryList.implicitHeight + 16
            radius: InstallerTheme.radius
            color: InstallerTheme.sidebar
            border.color: InstallerTheme.border

            ColumnLayout {
                id: categoryList
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 3

                Repeater {
                    model: root.categories
                    Button {
                        id: categoryButton
                        required property var modelData
                        required property int index
                        readonly property bool selectedCategory: root.categoryIndex === index
                        readonly property color ink: selectedCategory ? InstallerTheme.primaryText : InstallerTheme.text
                        objectName: "software-category-" + index
                        Layout.fillWidth: true
                        implicitHeight: 34
                        leftPadding: 9
                        rightPadding: 8
                        text: modelData.title
                        hoverEnabled: true
                        onClicked: root.activeCategory = index
                        background: Rectangle {
                            radius: 7
                            color: categoryButton.selectedCategory ? InstallerTheme.primary
                                   : categoryButton.hovered ? InstallerTheme.hover : "transparent"
                            border.color: categoryButton.activeFocus ? InstallerTheme.text : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 8
                            Canvas {
                                Layout.preferredWidth: 17
                                Layout.preferredHeight: 16
                                property color ink: categoryButton.ink
                                onInkChanged: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = ink
                                    ctx.lineWidth = 1.4
                                    ctx.lineJoin = "round"
                                    ctx.beginPath()
                                    ctx.moveTo(2, 13)
                                    ctx.lineTo(2, 3)
                                    ctx.lineTo(7, 3)
                                    ctx.lineTo(9, 5)
                                    ctx.lineTo(15, 5)
                                    ctx.lineTo(15, 13)
                                    ctx.closePath()
                                    ctx.stroke()
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: categoryButton.text
                                elide: Text.ElideRight
                                color: categoryButton.ink
                                font.family: InstallerTheme.font
                                font.pixelSize: 13
                                font.weight: categoryButton.selectedCategory ? Font.DemiBold : Font.Normal
                            }
                            Text {
                                text: categoryButton.modelData.apps.length
                                color: categoryButton.selectedCategory ? categoryButton.ink : InstallerTheme.muted
                                font.family: InstallerTheme.font
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: appList.implicitHeight + 16
            radius: InstallerTheme.radius
            color: InstallerTheme.sidebar
            border.color: InstallerTheme.border

            ColumnLayout {
                id: appList
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 5
                Repeater {
                    model: root.currentCategory ? root.currentCategory.apps : []
                    CheckBox {
                        id: appRow
                        required property var modelData
                        readonly property var details: root.appDetails[modelData.id]
                        objectName: "software-" + modelData.id
                        Layout.fillWidth: true
                        implicitHeight: 46
                        leftPadding: 10
                        rightPadding: 10
                        topPadding: 5
                        bottomPadding: 5
                        hoverEnabled: true
                        text: modelData.title
                        checked: root.controller.software.includes(modelData.id)
                        onToggled: root.controller.toggleSoftware(modelData.id, checked)
                        background: Rectangle {
                            radius: 7
                            color: appRow.checked ? InstallerTheme.selected
                                   : appRow.hovered ? InstallerTheme.hover : InstallerTheme.surface
                            border.color: appRow.activeFocus ? InstallerTheme.text
                                          : appRow.checked ? InstallerTheme.heroDivider : InstallerTheme.border
                        }
                        indicator: Rectangle {
                            x: appRow.leftPadding
                            y: (appRow.height - height) / 2
                            width: 18
                            height: 18
                            radius: 4
                            color: appRow.checked ? InstallerTheme.primary : "transparent"
                            border.color: appRow.checked ? InstallerTheme.primary : InstallerTheme.subtle
                            Text {
                                anchors.centerIn: parent
                                text: "✓"
                                visible: appRow.checked
                                color: InstallerTheme.primaryText
                                font.pixelSize: 14
                                font.bold: true
                            }
                        }
                        contentItem: RowLayout {
                            spacing: 9
                            Item { Layout.preferredWidth: 18 }
                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 8
                                color: Qt.rgba(appRow.detailsColor.r, appRow.detailsColor.g, appRow.detailsColor.b, 0.14)
                                Text {
                                    anchors.centerIn: parent
                                    text: appRow.details[0]
                                    color: appRow.detailsColor
                                    font.family: InstallerTheme.font
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: appRow.text
                                    elide: Text.ElideRight
                                    color: InstallerTheme.text
                                    font.family: InstallerTheme.font
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: root.controller.t(appRow.details[2], appRow.details[3])
                                    elide: Text.ElideRight
                                    color: InstallerTheme.muted
                                    font.family: InstallerTheme.font
                                    font.pixelSize: 11
                                }
                            }
                        }
                        readonly property color detailsColor: details[1]
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: selectionSummary.implicitHeight + 18
        radius: InstallerTheme.radius
        color: InstallerTheme.surface
        border.color: InstallerTheme.border

        RowLayout {
            id: selectionSummary
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
            spacing: 10
            Text {
                Layout.alignment: Qt.AlignTop
                text: root.controller.t("Selected apps", "Выбранные программы") + " (" + root.selected.length + ")"
                color: InstallerTheme.accent
                font.family: InstallerTheme.font
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                color: InstallerTheme.text
                font.family: InstallerTheme.font
                font.pixelSize: 12
                wrapMode: Text.Wrap
                text: root.selected.map(option => option.title).join(", ")
                      || root.controller.t("None", "Нет")
            }
        }
    }
}
