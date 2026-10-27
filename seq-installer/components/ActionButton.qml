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
        color: InstallerTheme.text
        font.family: InstallerTheme.font
        font.pixelSize: 13
        font.weight: root.primary ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: 7
        color: root.down ? InstallerTheme.selected : root.primary ? (root.hovered ? "#6b75ef" : InstallerTheme.primary) :
                                                                    root.hovered ? InstallerTheme.hover :
                                                                                   InstallerTheme.surface
        border.color: root.activeFocus ? InstallerTheme.accent : root.primary ? "#8390ff" :
                                                                                InstallerTheme.border

        Behavior on color {
            ColorAnimation {
                duration: 110
            }
        }
    }
}
