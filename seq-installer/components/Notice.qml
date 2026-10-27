import QtQuick
import "../theme"

Rectangle {
    id: root
    property string text: ""
    property bool warning: false
    implicitHeight: message.implicitHeight + 26
    color: warning ? "#221f24" : "#131e33"
    radius: 8
    border.color: warning ? "#514334" : "#2a3b62"
    Text {
        id: message
        anchors.fill: parent
        anchors.margins: 13
        text: root.text
        textFormat: Text.PlainText
        color: root.warning ? InstallerTheme.warning : InstallerTheme.muted
        font.family: InstallerTheme.font
        font.pixelSize: 11
        wrapMode: Text.Wrap
        lineHeight: 1.3
    }
}
