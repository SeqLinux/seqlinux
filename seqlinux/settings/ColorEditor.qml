// Accent palette and validated custom RGB input.
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    signal edited(string color)
    spacing: 10
    GridLayout {
        columns: 8
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: SettingsSchema.accents
            delegate: HoverButton {
                required property string modelData
                width: 30
                height: 30
                radius: 10
                color: modelData
                border.width: Preferences.accent.toLowerCase() === modelData ? 2 : 0
                border.color: Theme.text
                onClicked: root.edited(modelData)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        InputField {
            id: hex
            Layout.preferredWidth: 125
            text: Preferences.accent
            maximumLength: 7
            placeholderText: "#72db85"
            validator: RegularExpressionValidator {
                regularExpression: /#[0-9a-fA-F]{6}/
            }
            onAccepted: if (acceptableInput)
                            root.edited(text)
        }
        ActionButton {
            text: "Apply color"
            enabled: hex.acceptableInput
            onClicked: root.edited(hex.text)
        }
    }
}
