import QtQuick
import QtQuick.Controls
import "../theme"

TextField {
    id: root
    implicitHeight: 42
    color: InstallerTheme.text
    selectionColor: InstallerTheme.selected
    selectedTextColor: InstallerTheme.text
    placeholderTextColor: InstallerTheme.subtle
    font.family: InstallerTheme.font
    font.pixelSize: 13
    leftPadding: 13
    rightPadding: 13
    selectByMouse: true
    background: Rectangle {
        radius: InstallerTheme.radius
        color: root.activeFocus ? InstallerTheme.selected : InstallerTheme.surface
        border.color: root.activeFocus ? InstallerTheme.accent : InstallerTheme.border
        border.width: 1
    }
}
