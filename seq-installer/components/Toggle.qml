import QtQuick
import QtQuick.Controls
import "../theme"

CheckBox {
    id: root
    spacing: 10
    font.family: InstallerTheme.font
    font.pixelSize: 12
    opacity: enabled ? 1 : 0.5
    indicator: Rectangle {
        implicitWidth: 18
        implicitHeight: 18
        x: root.leftPadding
        y: (root.height - height) / 2
        radius: 4
        color: root.checked ? InstallerTheme.primary : InstallerTheme.surface
        border.color: root.activeFocus || root.checked ? InstallerTheme.accent : InstallerTheme.subtle
        Text {
            anchors.centerIn: parent
            text: root.checked ? "✓" : ""
            color: InstallerTheme.primaryText
            font.pixelSize: 13
        }
    }
    contentItem: Text {
        text: root.text
        color: InstallerTheme.text
        font: root.font
        leftPadding: root.indicator.width + root.spacing
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
    }
}
