import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root
    required property var controller
    property string title: ""
    property string subtitle: ""
    default property alias body: bodyLayout.data
    readonly property bool compact: width < 670
    implicitHeight: frameLayout.implicitHeight
    data: [
        ColumnLayout {
            id: frameLayout
            anchors.fill: parent
            spacing: root.compact ? 9 : 12
            Text {
                Layout.fillWidth: true
                text: root.title
                color: InstallerTheme.text
                font.family: InstallerTheme.font
                font.pixelSize: root.compact ? 24 : 26
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.subtitle
                color: InstallerTheme.muted
                font.family: InstallerTheme.font
                font.pixelSize: 12
                wrapMode: Text.Wrap
                lineHeight: 1.3
            }
            Item {
                implicitHeight: root.compact ? 3 : 5
            }
            ColumnLayout {
                id: bodyLayout
                Layout.fillWidth: true
                spacing: root.compact ? 9 : 12
            }
            Item {
                Layout.fillHeight: true
            }
        }
    ]
}
