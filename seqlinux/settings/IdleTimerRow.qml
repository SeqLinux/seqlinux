import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../config"

Rectangle {
    id: root
    required property string title
    property int minutes: 0
    signal edited(int value)
    implicitHeight: 70
    radius: Theme.radiusMedium
    color: Theme.surface
    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        SpinBox {
            id: timer
            objectName: "idle-minutes"
            from: 0
            to: 1440
            value: root.minutes
            editable: true
            Layout.preferredWidth: 160
            font.family: Theme.uiFont
            font.pixelSize: 13
            palette {
                text: Theme.text
                base: Theme.surfaceHover
                button: Theme.surfaceHover
                buttonText: Theme.accent
            }
            textFromValue: function (value) {
                return value === 0 ? "Never" : value + " min"
            }
            valueFromText: function (text) {
                return text.trim().toLowerCase() === "never" ? 0 : parseInt(text, 10)
            }
            validator: RegularExpressionValidator {
                regularExpression: /(?:Never|\d{1,4}(?: min)?)/
            }
            background: Rectangle {
                color: Theme.surfaceHover
                radius: 8
                border.color: timer.activeFocus ? Theme.accent : Theme.border
            }
            onValueModified: root.edited(value)
        }
    }
}
