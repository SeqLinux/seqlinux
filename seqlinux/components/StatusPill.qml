// Compact panel indicator with optional text and a common click surface.
import QtQuick
import QtQuick.Layouts
import "../config"

HoverButton {
    id: root

    property string icon: ""
    property string label: ""
    property color contentColor: Theme.text

    implicitWidth: content.implicitWidth + 18
    implicitHeight: 30
    color: mouseArea.pressed ? Theme.surfacePressed : mouseArea.containsMouse ? Theme.surfaceHover :
                                                                                Theme.surface

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: root.icon
            color: root.contentColor
            font.family: Theme.iconFont
            font.pixelSize: 14
            renderType: Text.NativeRendering
        }

        Text {
            visible: root.label.length > 0
            text: root.label
            color: root.contentColor
            font.family: Theme.uiFont
            font.pixelSize: 12
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
    }
}
