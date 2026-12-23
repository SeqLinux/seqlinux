import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

AbstractButton {
    id: root
    property string heading: ""
    property string description: ""
    required property string previewStyle
    readonly property bool plasma: previewStyle === "plasma"
    readonly property bool seq: previewStyle === "seq"
    readonly property bool gnome: previewStyle === "gnome"
    checkable: true
    readonly property bool compact: width < 216
    implicitHeight: Math.max(compact ? 190 : 224, contentItem.implicitHeight + topPadding + bottomPadding)
    hoverEnabled: true
    Accessible.name: heading
    Accessible.description: description
    padding: compact ? 10 : 14
    background: Rectangle {
        radius: 10
        color: root.checked ? InstallerTheme.selected : root.hovered ? InstallerTheme.hover :
                                                                        InstallerTheme.surface

        border.color: root.checked || root.activeFocus ? InstallerTheme.accent : InstallerTheme.border
        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }
    contentItem: ColumnLayout {
        spacing: root.compact ? 7 : 9
        Rectangle {
            id: thumbnail
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 86 : 110
            color: InstallerTheme.background
            border.color: InstallerTheme.border
            radius: InstallerTheme.radius
            clip: true
            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: "../assets/misty-valleys.png"
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                x: 8
                y: root.plasma ? thumbnail.height - height - 8 : 8
                width: thumbnail.width - 16
                height: root.seq ? 15 : 12
                radius: root.seq ? height / 2 : 3
                color: InstallerTheme.sidebar
                border.color: InstallerTheme.border
                Row {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: root.gnome ? 2 : root.plasma ? 5 : 3
                        Rectangle {
                            required property int index
                            width: 5
                            height: 5
                            radius: root.seq ? 2 : 1
                            color: index === 0 ? InstallerTheme.accent : InstallerTheme.subtle
                        }
                    }
                }
            }
            Image {
                visible: root.seq
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 6
                width: Math.min(43, thumbnail.width * 0.3)
                height: width
                source: "../assets/seqlinux-mark.svg"
                fillMode: Image.PreserveAspectFit
            }
            Row {
                visible: root.gnome
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 13
                spacing: 5
                Repeater {
                    model: 4
                    Rectangle {
                        width: 10
                        height: 10
                        radius: 3
                        color: InstallerTheme.selected
                        border.color: InstallerTheme.heroDivider
                    }
                }
            }
            Rectangle {
                visible: !root.seq && !root.gnome
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.plasma ? thumbnail.width * 0.08 : 0
                width: thumbnail.width * (root.plasma ? 0.53 : 0.58)
                height: 50
                radius: 4
                color: root.plasma ? InstallerTheme.surface : InstallerTheme.background
                border.color: InstallerTheme.heroDivider
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 4
                    height: 6
                    radius: 2
                    color: InstallerTheme.selected
                }
                Text {
                    visible: !root.plasma
                    x: 8
                    y: 17
                    text: ">_"
                    color: InstallerTheme.accent
                    font.pixelSize: 10
                    font.family: "monospace"
                }
                Rectangle {
                    visible: root.plasma
                    x: 5
                    y: 14
                    width: parent.width * 0.24
                    height: parent.height - 19
                    radius: 2
                    color: InstallerTheme.selected
                }
                Grid {
                    visible: root.plasma
                    x: parent.width * 0.34
                    y: 17
                    columns: 3
                    spacing: 4
                    Repeater {
                        model: 6
                        Rectangle {
                            width: 6
                            height: 5
                            radius: 1
                            color: InstallerTheme.accent
                        }
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: root.heading
            wrapMode: Text.Wrap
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
            text: root.checked ? "☑" : "☐"
            color: root.checked ? InstallerTheme.accent : InstallerTheme.muted
            font.pixelSize: 19
        }
    }
}
