// Reusable two-line menu item; callers provide the action and active state.
import QtQuick
import QtQuick.Layouts
import "../config"

HoverButton {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool destructive: false

    implicitHeight: subtitle.length > 0 ? 58 : 48
    opacity: enabled ? 1 : 0.45
    mouseArea.enabled: enabled
    border.width: activeFocus ? 1 : 0
    border.color: Theme.accent
    color: mouseArea.pressed ? Theme.surfacePressed : root.active ? Theme.accentSoft : mouseArea.containsMouse
                                                                    ? Theme.surfaceHover : "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        Rectangle {
            visible: root.icon.length > 0
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 10
            color: root.destructive ? "#24ef7373" : Theme.accentSoft

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.destructive ? Theme.critical : Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 15
                renderType: Text.NativeRendering
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                Layout.fillWidth: true
                text: root.title
                color: root.destructive ? Theme.critical : Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }

            Text {
                visible: root.subtitle.length > 0
                Layout.fillWidth: true
                text: root.subtitle
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }

        Text {
            visible: root.mouseArea.containsMouse
            text: "›"
            color: Theme.textMuted
            font.pixelSize: 18
        }
    }
}
