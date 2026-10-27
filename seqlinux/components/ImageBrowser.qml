// An embedded chooser avoids normal Qt dialogs behind a layer-shell overlay.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import "../config"

ColumnLayout {
    id: root
    property bool opened: false
    readonly property string homeUrl: "file://" + encodeURI(Quickshell.env("HOME")).replace(/#/g, "%23").replace(
                                          /\?/g, "%3F")
    signal chosen(string url)
    visible: opened
    spacing: 6

    function open() {
        opened = true
    }
    function close() {
        opened = false
    }
    FolderListModel {
        id: files
        folder: root.homeUrl
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.bmp"]
        caseSensitive: false
        showDirsFirst: true
        showDotAndDotDot: false
        showOnlyReadable: true
    }
    RowLayout {
        ActionButton {
            text: "Home"
            onClicked: files.folder = root.homeUrl
        }
        ActionButton {
            text: "Up"
            enabled: files.folder.toString() !== "file:///"
            onClicked: files.folder = files.parentFolder
        }
        Item {
            Layout.fillWidth: true
        }
        ActionButton {
            text: "Cancel"
            onClicked: root.close()
        }
    }
    Text {
        Layout.fillWidth: true
        text: decodeURIComponent(files.folder.toString().replace(/^file:\/\//, ""))
        elide: Text.ElideLeft
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
    ListView {
        id: listing
        Layout.fillWidth: true
        Layout.preferredHeight: 220
        clip: true
        spacing: 3
        model: files
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        delegate: HoverButton {
            id: fileRow
            required property string fileName
            required property url fileUrl
            required property bool fileIsDir
            width: listing.width - 12
            height: 38
            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                Text {
                    text: fileRow.fileIsDir ? "󰉋" : "󰋩"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                }
                Text {
                    Layout.fillWidth: true
                    text: fileRow.fileName
                    elide: Text.ElideMiddle
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                }
            }
            onClicked: {
                if (fileIsDir) {
                    files.folder = fileUrl
                    listing.positionViewAtBeginning()
                } else {
                    root.chosen(fileUrl.toString())
                    root.close()
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: files.count === 0
            text: files.status === FolderListModel.Loading ? "Loading…" : "No images or folders"
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: 12
        }
    }
}
