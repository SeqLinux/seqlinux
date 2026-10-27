import QtQuick
import QtQuick.Layouts
import "../config"

RowLayout {
    property string label: ""
    property string value: ""
    Layout.fillWidth: true
    spacing: 12
    Text {
        text: parent.label
        Layout.preferredWidth: 115
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    Text {
        text: parent.value
        Layout.fillWidth: true
        wrapMode: Text.WrapAnywhere
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
}
