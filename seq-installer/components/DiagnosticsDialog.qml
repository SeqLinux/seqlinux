import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Dialog {
    id: root
    property var backend: null
    objectName: "diagnostics-dialog"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(920, parent ? parent.width - 36 : 920)
    height: Math.min(650, parent ? parent.height - 36 : 650)
    modal: true
    title: "Installation diagnostics"
    padding: 22
    header: DialogTitle { text: root.title }
    Overlay.modal: Rectangle { color: "#99000000" }
    onOpened: if (backend) backend.refresh()
    background: Rectangle {
        color: InstallerTheme.background
        radius: 14
        border.color: InstallerTheme.border
    }
    contentItem: ColumnLayout {
        spacing: 12
        Text {
            Layout.fillWidth: true
            text: root.backend ? root.backend.status : "Diagnostics are not available in design preview."
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            TextArea {
                objectName: "diagnostics-text"
                readOnly: true
                selectByMouse: true
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                text: root.backend ? root.backend.text : ""
                color: InstallerTheme.text
                selectionColor: InstallerTheme.selected
                selectedTextColor: InstallerTheme.text
                font.family: "monospace"
                font.pixelSize: 12
                background: Rectangle { color: InstallerTheme.surface; radius: 6 }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: root.backend !== null && root.backend.savedPath.length > 0
            text: root.backend ? "Saved: " + root.backend.savedPath : ""
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            color: InstallerTheme.accent
            font.pixelSize: 12
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                objectName: "diagnostics-refresh"
                text: "Refresh"
                enabled: root.backend !== null && !root.backend.busy
                onClicked: root.backend.refresh()
            }
            ActionButton {
                objectName: "diagnostics-save"
                text: "Save report"
                enabled: root.backend !== null && !root.backend.busy && root.backend.text.length > 0
                onClicked: root.backend.save()
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: "Close"
                onClicked: root.close()
            }
        }
    }
}
