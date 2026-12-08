import QtQuick
import QtQuick.Controls
import "../theme"

Button {
    id: root
    property bool primary: false
    implicitHeight: 40
    implicitWidth: Math.max(108, contentItem.implicitWidth + 36)
    hoverEnabled: true
    leftPadding: 18
    rightPadding: 18
    opacity: enabled ? 1 : 0.38
    contentItem: Text {
        text: root.text
        color: root.primary ? InstallerTheme.primaryText : InstallerTheme.text
        font.family: InstallerTheme.font
        font.pixelSize: 13
        font.weight: root.primary ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: InstallerTheme.radius
        color: root.primary
               ? (root.down ? InstallerTheme.primaryPressed
                            : root.hovered ? InstallerTheme.primaryHover : InstallerTheme.primary)
               : (root.down ? InstallerTheme.selected : root.hovered ? InstallerTheme.hover : InstallerTheme.surface)
        border.color: root.activeFocus ? InstallerTheme.text
                                       : root.primary ? InstallerTheme.primary : InstallerTheme.border

        Behavior on color {
            ColorAnimation {
                duration: 110
            }
        }
    }
}
