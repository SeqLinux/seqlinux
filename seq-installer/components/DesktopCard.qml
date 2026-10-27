import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

AbstractButton {
    id: root
    property string heading: ""
    property string description: ""
    property bool plasma: false
    property bool selected: false
    implicitHeight: 240
    hoverEnabled: true
    Accessible.name: heading
    Accessible.description: description
    padding: 14
    background: Rectangle {
        radius: 10
        color: root.selected ? InstallerTheme.selected : root.hovered ? InstallerTheme.hover :
                                                                        InstallerTheme.surface

        border.color: root.selected || root.activeFocus ? InstallerTheme.accent : InstallerTheme.border
        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }
    contentItem: ColumnLayout {
        spacing: 11
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 115
            color: "#070b13"
            radius: 5
            clip: true
            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: "../assets/landscape.svg"
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                x: 7
                y: root.plasma ? parent.height - 19 : 7
                width: parent.width - 14
                height: 12
                radius: 3
                color: "#dc0c1222"
                Row {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: root.plasma ? 5 : 3
                        Rectangle {
                            required property int index
                            width: 5
                            height: 5
                            radius: 1
                            color: index === 0 ? InstallerTheme.accent : "#7283aa"
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: "12:45"
                    color: InstallerTheme.text
                    font.pixelSize: 5
                }
            }
            Rectangle {
                visible: root.plasma
                width: parent.width * 0.43
                height: 57
                x: parent.width * 0.46
                y: 23
                radius: 3
                color: "#d8e1ee"
                Rectangle {
                    x: 4
                    y: 6
                    width: parent.width - 8
                    height: 5
                    color: "#8ea3c4"
                }
                Rectangle {
                    x: 4
                    y: 17
                    width: parent.width * 0.3
                    height: 32
                    color: "#b9c6d9"
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: root.heading
            color: InstallerTheme.text
            font.family: InstallerTheme.font
            font.pixelSize: 16
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            Layout.fillWidth: true
            text: root.description
            color: InstallerTheme.muted
            font.family: InstallerTheme.font
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.selected ? "●" : "○"
            color: root.selected ? InstallerTheme.accent : InstallerTheme.muted
            font.pixelSize: 19
        }
    }
}
