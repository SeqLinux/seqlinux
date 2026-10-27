// Quick control with a separate settings action; the backend owns its state.
import QtQuick
import QtQuick.Layouts
import "../config"

HoverButton {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool checked: false
    property bool available: true
    property bool settingsAvailable: false
    signal settingsClicked

    implicitHeight: 76
    opacity: available ? 1 : 0.45
    color: checked ? Theme.accentSoft : mouseArea.pressed ? Theme.surfacePressed : mouseArea.containsMouse
                                                            ? Theme.surfaceHover : Theme.surface

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            radius: 12
            color: root.checked ? Theme.accent : Theme.surfaceHover
            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.checked ? "#0d160f" : Theme.textMuted
                font.family: Theme.iconFont
                font.pixelSize: 16
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: root.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: root.subtitle
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        HoverButton {
            visible: root.settingsAvailable
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            color: mouseArea.containsMouse ? Theme.surfacePressed : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰒓"
                color: Theme.textMuted
                font.family: Theme.iconFont
                font.pixelSize: 13
            }

            onClicked: root.settingsClicked()
        }
    }
}
