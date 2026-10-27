pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../theme"

ComboBox {
    id: root
    implicitHeight: 42
    implicitWidth: 240
    leftPadding: 13
    rightPadding: 30
    font.family: InstallerTheme.font
    font.pixelSize: 12
    palette.text: InstallerTheme.text
    palette.buttonText: InstallerTheme.text
    palette.base: InstallerTheme.surface
    palette.highlight: InstallerTheme.selected
    palette.highlightedText: InstallerTheme.text
    contentItem: Text {
        text: root.displayText
        color: root.enabled ? InstallerTheme.text : InstallerTheme.subtle
        font: root.font
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Text {
        x: root.width - 25
        y: (root.height - height) / 2
        text: "⌄"
        color: InstallerTheme.accent
        font.pixelSize: 18
    }
    background: Rectangle {
        color: InstallerTheme.surface
        radius: 7
        border.color: root.activeFocus ? InstallerTheme.accent : InstallerTheme.border
    }
    delegate: ItemDelegate {
        id: optionDelegate
        required property int index
        required property var modelData
        width: root.width
        text: String(modelData)
        highlighted: root.highlightedIndex === index
        palette.text: InstallerTheme.text
        background: Rectangle {
            color: optionDelegate.highlighted ? InstallerTheme.selected : InstallerTheme.surface
        }
    }
    popup.background: Rectangle {
        color: InstallerTheme.surface
        border.color: InstallerTheme.border
        radius: 7
    }
    popup.height: Math.min(280, popup.contentItem.implicitHeight + popup.topPadding + popup.bottomPadding)
}
