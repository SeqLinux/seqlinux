// Reusable text action with the shared hover, press and disabled states.
import QtQuick
import "../config"

HoverButton {
    id: root
    property string text: ""
    implicitWidth: label.implicitWidth + 24
    implicitHeight: 34
    color: mouseArea.containsMouse ? Theme.surfaceHover : Theme.accentSoft
    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.enabled ? Theme.text : Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    opacity: enabled ? 1 : 0.45
    mouseArea.enabled: root.enabled
}
