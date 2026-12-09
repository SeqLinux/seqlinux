import QtQuick
import QtQuick.Layouts
import "../components"

PageFrame {
    id: root
    title: controller.t("Choose your desktop", "Выберите рабочее окружение")
    subtitle: controller.t("Choose SeqShell, a minimal Hyprland session, or KDE Plasma.",
                           "Выберите SeqShell, минимальный Hyprland или KDE Plasma.")
    RowLayout {
        Layout.fillWidth: true
        spacing: 14
        DesktopCard {
            objectName: "desktop-seq"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "Seq Desktop"
            previewStyle: "seq"
            description: root.controller.t("Hyprland + SeqShell\nFocused. Minimal. Yours.",
                                           "Hyprland + SeqShell\nМинимализм и собственная оболочка.")
            selected: ["seq", "both"].indexOf(root.controller.desktop) >= 0
            onClicked: root.controller.desktop = "seq"
        }
        DesktopCard {
            objectName: "desktop-hyprland"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "Hyprland"
            previewStyle: "hyprland"
            description: root.controller.t("Without SeqShell\nWaybar + Wofi. Configure it your way.",
                                           "Без SeqShell\nWaybar + Wofi. Настройте по-своему.")
            selected: ["hyprland", "hyprland-plasma"].indexOf(root.controller.desktop) >= 0
            onClicked: root.controller.desktop = "hyprland"
        }
        DesktopCard {
            objectName: "desktop-plasma"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "KDE Plasma"
            previewStyle: "plasma"
            description: root.controller.t("A familiar desktop\nFlexible and full-featured.",
                                           "Привычный рабочий стол\nГибкость и широкие возможности.")
            selected: root.controller.desktop === "plasma"
            onClicked: root.controller.desktop = "plasma"
        }
    }
    Toggle {
        objectName: "desktop-both"
        Layout.fillWidth: true
        visible: root.controller.desktop !== "plasma"
        text: root.controller.t("Also install KDE Plasma · choose your session at sign-in",
                                "Также установить KDE Plasma · выбор сеанса при входе")
        checked: ["both", "hyprland-plasma"].indexOf(root.controller.desktop) >= 0
        onToggled: {
            const minimal = ["hyprland", "hyprland-plasma"].indexOf(root.controller.desktop) >= 0
            root.controller.desktop = checked ? (minimal ? "hyprland-plasma" : "both") : (minimal ? "hyprland" : "seq")
        }
    }
}
