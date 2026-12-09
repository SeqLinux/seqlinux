import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("Choose your desktops", "Выберите рабочие окружения")
    subtitle: controller.t("Select any combination. If you select several, you can switch sessions at sign-in.",
                           "Выберите любое сочетание. Если окружений несколько, сеанс можно выбрать при входе.")

    RowLayout {
        Layout.fillWidth: true
        spacing: 14
        DesktopCard {
            objectName: "desktop-hyprland"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "Hyprland"
            previewStyle: root.controller.hyprlandProfile
            description: root.controller.t("Tiling Wayland session", "Тайлинговый сеанс Wayland")
            checked: root.controller.hasHyprland
            onClicked: root.controller.toggleDesktop(root.controller.hyprlandProfile)
        }
        DesktopCard {
            objectName: "desktop-plasma"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "KDE Plasma"
            previewStyle: "plasma"
            description: root.controller.t("Customizable desktop", "Гибко настраиваемый рабочий стол")
            checked: root.controller.desktop.includes("plasma")
            onClicked: root.controller.toggleDesktop("plasma")
        }
        DesktopCard {
            objectName: "desktop-gnome"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            heading: "GNOME"
            previewStyle: "gnome"
            description: root.controller.t("Workspaces and Activities", "Рабочие пространства и обзор окон")
            checked: root.controller.desktop.includes("gnome")
            onClicked: root.controller.toggleDesktop("gnome")
        }
    }

    RowLayout {
        visible: root.controller.hasHyprland
        Layout.fillWidth: true
        spacing: 12
        Text {
            text: root.controller.t("Hyprland profile", "Профиль Hyprland")
            color: InstallerTheme.text
            font.family: InstallerTheme.font
            font.pixelSize: 12
        }
        Select {
            objectName: "hyprland-profile"
            Layout.fillWidth: true
            Accessible.name: root.controller.t("Hyprland profile", "Профиль Hyprland")
            model: [root.controller.t("Seq Desktop · SeqShell", "Seq Desktop · SeqShell"),
                    root.controller.t("Minimal · Waybar and Wofi", "Минимальный · Waybar и Wofi")]
            currentIndex: root.controller.hyprlandProfile === "seq" ? 0 : 1
            onActivated: index => root.controller.chooseHyprlandProfile(index === 0 ? "seq" : "hyprland")
        }
    }

    Toggle {
        objectName: "desktop-none"
        Layout.fillWidth: true
        text: root.controller.t("Console only · no graphical desktop", "Только консоль · без графического окружения")
        checked: !root.controller.hasDesktop
        onToggled: root.controller.desktop = checked ? [] : [root.controller.hyprlandProfile]
    }
}
