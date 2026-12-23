import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Dialog {
    id: root
    required property var controller
    property var backend: null
    property bool failed: false
    readonly property bool supported: backend !== null && typeof backend.sendReport === "function"
    readonly property bool sending: supported && backend.sending
    readonly property bool sent: supported && backend.reportId.length > 0
    readonly property string preview: {
        if (!supported)
            return ""
        // Reading text here keeps the preview in sync when diagnostics finish.
        const includeLog = includeDiagnostics.checked && backend.text.length > 0
        return backend.report(failed, controller.desktopName, controller.backend.stage, includeLog)
    }

    function showReport(installationFailed) {
        if (!supported || sending)
            return
        failed = installationFailed
        includeDiagnostics.checked = false
        backend.resetReport()
        open()
    }

    objectName: "report-dialog"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(780, parent ? parent.width - 36 : 780)
    height: Math.min(570, parent ? parent.height - 36 : 570)
    title: controller.t("Installation report", "Отчёт об установке")
    modal: true
    closePolicy: sending ? Popup.NoAutoClose : Popup.CloseOnEscape
    padding: 22
    header: DialogTitle { text: root.title }
    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle {
        color: InstallerTheme.background
        radius: 14
        border.color: InstallerTheme.border
    }
    contentItem: ColumnLayout {
        spacing: 12

        Text {
            Layout.fillWidth: true
            text: root.controller.t("Review the data below before sending it to SeqLinux.",
                                    "Проверьте данные ниже перед отправкой в SeqLinux.")
            color: InstallerTheme.muted
            wrapMode: Text.Wrap
        }
        Toggle {
            id: includeDiagnostics
            Layout.fillWidth: true
            objectName: "report-include-diagnostics"
            visible: root.failed
            enabled: !root.sending && !root.sent
            text: root.controller.t("Include filtered diagnostic log", "Приложить отфильтрованный журнал")
            onToggled: {
                if (checked && !root.backend.busy && !root.backend.text.length)
                    root.backend.refresh()
            }
        }
        Text {
            Layout.fillWidth: true
            visible: root.failed && includeDiagnostics.checked
            text: root.supported ? root.backend.status : ""
            textFormat: Text.PlainText
            color: InstallerTheme.muted
            wrapMode: Text.Wrap
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            TextArea {
                objectName: "report-preview"
                text: root.preview
                textFormat: TextEdit.PlainText
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: InstallerTheme.text
                font.family: "monospace"
                background: Rectangle { color: InstallerTheme.surface; radius: 6 }
            }
        }
        TextArea {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.supported ? [root.backend.reportStatus, root.backend.savedPath]
                                   .filter(value => value.length > 0).join("\n") : ""
            readOnly: true
            selectByMouse: true
            textFormat: TextEdit.PlainText
            color: InstallerTheme.muted
            wrapMode: TextEdit.WrapAnywhere
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                objectName: "report-send"
                text: root.controller.t("Send report", "Отправить отчёт")
                primary: true
                enabled: root.supported && !root.sending && !root.sent
                         && (!includeDiagnostics.checked || !root.backend.busy)
                onClicked: root.backend.sendReport(root.preview)
            }
            ActionButton {
                text: root.controller.t("Save report", "Сохранить отчёт")
                enabled: root.supported && !root.sending && (!includeDiagnostics.checked || !root.backend.busy)
                onClicked: root.backend.saveReport(root.preview)
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: root.controller.t("Close", "Закрыть")
                enabled: !root.sending
                onClicked: root.close()
            }
        }
    }
}
