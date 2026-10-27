import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: !controller.isPreview ? (controller.backend.failed ? "Installation stopped" :
                                                                "Installing SeqLinux") : controller.t(
                                       "A preview of what’s next", "Как будет проходить установка")
    subtitle: !controller.isPreview ? (controller.backend.failed
                                       ? "Installation did not complete. Review the error below." :
                                         "SeqLinux is being installed. This may take a few minutes.") :
                                      controller.t(
                                          "Simulating installation. Your computer is not being modified.",
                                          "Имитация установки. Компьютер не изменяется.")
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 235
        color: InstallerTheme.surface
        radius: 10
        clip: true
        Image {
            anchors.fill: parent
            source: "../assets/landscape.svg"
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent
            color: "#25090e18"
        }
        Text {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 22
            text: "Simple. Powerful. Yours."
            color: InstallerTheme.text
            font.family: InstallerTheme.font
            font.pixelSize: 22
            font.weight: Font.DemiBold
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: !root.controller.isPreview ? root.controller.backend.message : [root.controller.t("Preparing a simulated disk…",
                                                                                                    "Подготовка вымышленного диска…"),
                                                                                  root.controller.t(
                                                                                      "Simulating file deployment…",
                                                                                      "Имитация копирования файлов…"),
                                                                                  root.controller.t(
                                                                                      "Simulating desktop setup…",
                                                                                      "Имитация настройки рабочего стола…"),
                                                                                  root.controller.t(
                                                                                      "Simulating account setup…",
                                                                                      "Имитация создания пользователя…"),
                                                                                  root.controller.t(
                                                                                      "Finishing the preview…",
                                                                                      "Завершение предпросмотра…")][root.controller.backend.stage]
            color: InstallerTheme.text
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
        Text {
            visible: root.controller.isPreview
            text: Math.round(root.controller.backend.progress) + "%"
            color: InstallerTheme.accent
            font.pixelSize: 13
        }
    }
    Rectangle {
        visible: root.controller.isPreview
        Layout.fillWidth: true
        implicitHeight: 8
        radius: 4
        color: InstallerTheme.border
        Rectangle {
            width: parent.width * root.controller.backend.progress / 100
            height: parent.height
            radius: 4
            color: InstallerTheme.primary
            Behavior on width {
                NumberAnimation {
                    duration: 150
                }
            }
        }
    }
    BusyIndicator {
        visible: !root.controller.isPreview && root.controller.backend.running
        running: visible
        Layout.alignment: Qt.AlignHCenter
        palette.dark: InstallerTheme.primary
    }
    Notice {
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? (root.controller.backend.failed
                 ? "Installation could not finish. Open Diagnostics and save the report before shutting down. No sudo password is needed. Do not boot or retry the incomplete installation before reviewing its partitions."
                 : root.controller.t("Keep this computer powered on until installation finishes.", "Не выключайте компьютер до завершения установки.")) :
                root.controller.t(
                    "This progress is driven by a local timer. No package manager, partition tool or privileged process is running.",
                    "Прогресс работает по локальному таймеру. Пакетный менеджер, программы разметки и привилегированные процессы не запускаются.")
    }
}
