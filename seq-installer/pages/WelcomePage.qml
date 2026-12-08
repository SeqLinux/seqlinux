import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("Install SeqLinux", "Установка SeqLinux")
    subtitle: controller.t("Choose your language, keyboard, disk and desktop.",
                           "Выберите язык, раскладку, диск и рабочий стол.")
    Item {
        id: banner
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(175, Math.round(width / 3.2))
        readonly property real corner: 15
        clip: true
        Image {
            anchors.fill: parent
            source: "../assets/misty-valleys.png"
            fillMode: Image.PreserveAspectCrop
            verticalAlignment: Image.AlignBottom
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#b00a1412" }
                GradientStop { position: 0.62; color: "#400a1412" }
                GradientStop { position: 1; color: "#000a1412" }
            }
        }
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Math.max(24, banner.width * 0.064)
            anchors.rightMargin: 20
            anchors.verticalCenterOffset: -banner.height * 0.08
            spacing: Math.max(20, banner.width * 0.039)
            Image {
                Layout.preferredWidth: Math.min(110, banner.width * 0.12)
                Layout.preferredHeight: Layout.preferredWidth
                source: "../assets/seqlinux-mark.svg"
                sourceSize: Qt.size(384, 384)
                fillMode: Image.PreserveAspectFit
            }
            Rectangle {
                implicitWidth: 1
                implicitHeight: Math.min(92, banner.height * 0.48)
                color: InstallerTheme.heroDivider
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 9
                Text {
                    text: "SeqLinux"
                    color: InstallerTheme.text
                    font.family: InstallerTheme.font
                    font.pixelSize: banner.width < 630 ? 32 : 43
                    font.weight: Font.Medium
                }
                Text {
                    Layout.fillWidth: true
                    text: "SIMPLE <font color='" + InstallerTheme.accent + "'>•</font> POWERFUL <font color='"
                          + InstallerTheme.accent + "'>•</font> YOURS"
                    textFormat: Text.StyledText
                    color: InstallerTheme.text
                    font.family: InstallerTheme.font
                    font.pixelSize: banner.width < 630 ? 10 : 12
                    font.letterSpacing: banner.width < 630 ? 1.4 : 2.8
                    wrapMode: Text.WordWrap
                }
            }
        }
        Canvas {
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = InstallerTheme.background
                ctx.fillRect(0, 0, width, height)
                ctx.globalCompositeOperation = "destination-out"
                const r = banner.corner
                ctx.beginPath()
                ctx.moveTo(r, 0)
                ctx.arcTo(width, 0, width, height, r)
                ctx.arcTo(width, height, 0, height, r)
                ctx.arcTo(0, height, 0, 0, r)
                ctx.arcTo(0, 0, width, 0, r)
                ctx.closePath()
                ctx.fill()
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: banner.corner
            color: "transparent"
            border.color: InstallerTheme.heroDivider
        }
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
