// Compact MPRIS controls; hide the player when available panel space is limited.
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

Rectangle {
    id: root

    required property var mediaService
    property bool allowed: true
    visible: mediaService.available && allowed
    width: visible ? Math.min(285, content.implicitWidth + 18) : 0
    height: 32
    radius: 11
    color: Theme.surface
    clip: true

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        spacing: 4

        HoverButton {
            Layout.preferredWidth: 25
            Layout.preferredHeight: 25
            visible: root.mediaService.player && root.mediaService.player.canGoPrevious
            Text {
                anchors.centerIn: parent
                text: "󰒮"
                color: Theme.textMuted
                font.family: Theme.iconFont
                font.pixelSize: 13
            }
            onClicked: root.mediaService.previous()
        }

        ColumnLayout {
            Layout.preferredWidth: 155
            Layout.maximumWidth: 155
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: root.mediaService.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Text {
                visible: Preferences.mediaArtist && root.mediaService.artist.length > 0
                Layout.fillWidth: true
                text: root.mediaService.artist
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 9
                elide: Text.ElideRight
            }
        }

        HoverButton {
            Layout.preferredWidth: 25
            Layout.preferredHeight: 25
            Text {
                anchors.centerIn: parent
                text: root.mediaService.playing ? "󰏤" : "󰐊"
                color: Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 13
            }
            onClicked: root.mediaService.togglePlaying()
        }

        HoverButton {
            Layout.preferredWidth: 25
            Layout.preferredHeight: 25
            visible: root.mediaService.player && root.mediaService.player.canGoNext
            Text {
                anchors.centerIn: parent
                text: "󰒭"
                color: Theme.textMuted
                font.family: Theme.iconFont
                font.pixelSize: 13
            }
            onClicked: root.mediaService.next()
        }
    }
}
