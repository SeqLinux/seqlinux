// Continuous value editor. Emit user edits without taking ownership of backend state.
import QtQuick
import QtQuick.Layouts
import "../config"

Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string detail: ""
    property real value: 0
    property bool available: true
    property bool settingsAvailable: false
    signal valueEdited(real value)
    signal settingsClicked

    implicitHeight: 82
    radius: 15
    color: Theme.surface
    opacity: available ? 1 : 0.45

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: root.icon
                color: Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 14
            }
            Text {
                text: root.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Text {
                Layout.fillWidth: true
                text: root.detail
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 10
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
            Text {
                text: Math.round(root.value * 100) + "%"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
            HoverButton {
                visible: root.settingsAvailable
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                color: mouseArea.containsMouse ? Theme.surfaceHover : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "󰒓"
                    color: Theme.textMuted
                    font.family: Theme.iconFont
                    font.pixelSize: 12
                }
                onClicked: root.settingsClicked()
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 18

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Theme.surfaceHover
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * root.value
                height: 6
                radius: 3
                color: Theme.accent
            }
            Rectangle {
                x: Math.max(0, Math.min(parent.width - width, parent.width * root.value - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                radius: 7
                color: Theme.text
                scale: sliderMouse.pressed ? 1.15 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.animationFast
                    }
                }
            }
            MouseArea {
                id: sliderMouse
                anchors.fill: parent
                enabled: root.available
                cursorShape: Qt.PointingHandCursor
                function updateValue(mouseX) {
                    root.valueEdited(Math.max(0, Math.min(1, mouseX / width)))
                }
                onPressed: function (mouse) {
                    updateValue(mouse.x)
                }
                onPositionChanged: function (mouse) {
                    if (pressed)
                        updateValue(mouse.x)
                }
            }
        }
    }
}
