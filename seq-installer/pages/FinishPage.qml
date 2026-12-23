import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    property bool reportingAvailable: false
    signal reportRequested
    title: !controller.isPreview ? "SeqLinux is installed" : controller.t("Preview complete",
                                                                          "Предпросмотр завершён")
    subtitle: !controller.isPreview
              ? controller.t("Welcome to your new system.", "Добро пожаловать в вашу новую систему.") :
                controller.t("You’ve reached the end of the SeqLinux installer concept.",
                             "Вы прошли весь сценарий прототипа установщика SeqLinux.")
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 30
    }
    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        width: 84
        height: 84
        radius: 42
        color: InstallerTheme.primary
        border.color: InstallerTheme.accent
        Text {
            anchors.centerIn: parent
            text: "✓"
            color: "white"
            font.pixelSize: 40
        }
    }
    Text {
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? "Installation completed.\nYour new system is ready for its first boot." : root.controller.t(
                    "Nothing was installed.\nYour computer is exactly as it was.",
                    "Ничего не установлено.\nВаш компьютер остался без изменений.")
        color: InstallerTheme.text
        font.pixelSize: 19
        font.family: InstallerTheme.font
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 1.4
        wrapMode: Text.Wrap
    }
    Text {
        Layout.fillWidth: true
        text: !root.controller.isPreview
              ? root.controller.t("Remove the installation media, then restart to begin using SeqLinux.",
                                  "Извлеките установочный носитель и перезагрузите компьютер для входа в SeqLinux.") :
                root.controller.t(
                    "No restart is needed. Review the design, then we can move on to a real installation inside a virtual machine.",
                    "Перезагрузка не нужна. После проверки дизайна можно перейти к настоящей установке в виртуальной машине.")
        color: InstallerTheme.muted
        font.pixelSize: 12
        font.family: InstallerTheme.font
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }
    Item {
        Layout.fillWidth: true
        visible: root.controller.isPreview
        Layout.preferredHeight: 20
    }
    Notice {
        Layout.fillWidth: true
        visible: root.controller.isPreview
        text: !root.controller.isPreview
              ? "" :
                root.controller.t("Test passwords and keyboard-test input have been cleared from the preview.",
                                  "Тестовые пароли и текст проверки клавиатуры очищены.")
    }
    ActionButton {
        Layout.alignment: Qt.AlignHCenter
        objectName: "success-report-button"
        visible: root.reportingAvailable && !root.controller.isPreview
        text: root.controller.t("Send report", "Отправить отчёт")
        onClicked: root.reportRequested()
    }
}
