import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("A fresh start. Your way.", "Новое начало. По-твоему.")
    subtitle: !controller.isPreview
              ? controller.t("Welcome to SeqLinux. Let’s make it yours.", "Добро пожаловать в SeqLinux. Настроим систему под вас.") :
                controller.t("Welcome to the SeqLinux installation preview.",
                             "Добро пожаловать в прототип установщика SeqLinux.")
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 235
        radius: 12
        color: InstallerTheme.surface
        clip: true
        Image {
            anchors.fill: parent
            source: "../assets/landscape.svg"
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "#0a090e18"
                }
                GradientStop {
                    position: 1
                    color: "#dd090e18"
                }
            }
        }
        Column {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 25
            spacing: 7
            Text {
                text: "Seq<span style='color:#a49aff'>Linux</span>"
                textFormat: Text.RichText
                font.family: InstallerTheme.font
                font.pixelSize: 44
                font.weight: Font.DemiBold
                color: InstallerTheme.text
            }
            Text {
                text: "Simple. Powerful. Yours."
                font.family: InstallerTheme.font
                font.pixelSize: 13
                color: "#ccd2ea"
            }
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.controller.t(
                  "Make yourself at home. We’ll walk through your language, keyboard, desktop and account — one clear step at a time.",
                  "Настройте язык, клавиатуру, рабочий стол и учётную запись — шаг за шагом, без терминала.")
        color: InstallerTheme.muted
        font.family: InstallerTheme.font
        font.pixelSize: 13
        wrapMode: Text.Wrap
        lineHeight: 1.4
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
