import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

AbstractButton {
    id: root
    property string heading: ""
    property string description: ""
    property string symbol: "○"
    property bool selected: false
    property bool compact: false
    Accessible.name: heading
    Accessible.description: description
    implicitHeight: compact ? 60 : 90
    implicitWidth: 300
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45
    contentItem: RowLayout {
        spacing: 15
        Text {
            text: root.selected ? "●" : root.symbol
            color: root.selected ? InstallerTheme.accent : InstallerTheme.muted
            font.pixelSize: 19
            Layout.preferredWidth: 26
            horizontalAlignment: Text.AlignHCenter
        }
        ColumnLayout {
            spacing: 5
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: root.heading
                textFormat: Text.PlainText
                color: InstallerTheme.text
                font.family: InstallerTheme.font
                font.pixelSize: 14
                font.weight: root.selected ? Font.DemiBold : Font.Normal
                wrapMode: Text.Wrap
            }
            Text {
                visible: text.length > 0
                Layout.fillWidth: true
                text: root.description
                textFormat: Text.PlainText
                color: InstallerTheme.muted
                font.family: InstallerTheme.font
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
        Text {
            visible: root.selected
            text: "✓"
            color: InstallerTheme.accent
            font.pixelSize: 18
        }
    }
    padding: 16
    background: Rectangle {
        radius: InstallerTheme.radius
        color: root.selected ? InstallerTheme.selected : root.hovered ? InstallerTheme.hover :
                                                                        InstallerTheme.surface

        border.color: root.selected || root.activeFocus ? InstallerTheme.accent : InstallerTheme.border
        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }
}
