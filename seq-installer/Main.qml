pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "theme"
import "models"
import "services"
import "components"
import "pages"

ApplicationWindow {
    id: window
    objectName: "seq-installer-preview"
    property alias controller: flow
    property alias previewBackend: simulation
    property alias credentialSource: accountPage
    property var installationBackend: null
    property var networkBackend: null
    property var diagnosticsBackend: null
    property bool animationsEnabled: true
    readonly property bool compactWindow: width < 960 || height < 680
    width: Math.min(1100, Screen.width - 60)
    height: Math.min(740, Screen.height - 90)
    minimumWidth: 880
    minimumHeight: 620
    visible: true
    flags: Qt.Dialog | Qt.WindowTitleHint | Qt.WindowSystemMenuHint | Qt.WindowCloseButtonHint
    title: "SeqLinux Installer — Preview"
    color: InstallerTheme.background
    onClosing: function (close) {
        if (!flow.isPreview && flow.backend.running)
            close.accepted = false
    }
    font.family: InstallerTheme.font
    palette.text: InstallerTheme.text
    palette.window: InstallerTheme.background
    palette.base: InstallerTheme.surface
    palette.highlight: InstallerTheme.primary
    palette.buttonText: InstallerTheme.text

    PreviewBackend {
        id: simulation
    }
    InstallerState {
        id: flow
        backend: window.installationBackend || simulation
    }
    Shortcut {
        sequence: "Alt+Right"
        enabled: flow.step < 10 && !networkDialog.opened && !diagnosticsDialog.opened && !reportDialog.opened
                 && !(flow.step === 9 && window.networkBackend && window.networkBackend.state.busy)
        onActivated: flow.next()
    }
    Shortcut {
        sequence: "Alt+Left"
        enabled: flow.step > 0 && flow.step < 10 && !networkDialog.opened && !diagnosticsDialog.opened && !reportDialog.opened
        onActivated: flow.back()
    }
    NetworkDialog {
        id: networkDialog
        backend: window.networkBackend
        controller: flow
    }
    DiagnosticsDialog {
        id: diagnosticsDialog
        backend: window.diagnosticsBackend
    }
    ReportDialog {
        id: reportDialog
        backend: window.diagnosticsBackend
        controller: flow
    }
    Connections {
        target: window.installationBackend
        ignoreUnknownSignals: true
        function onFailedChanged() {
            if (window.installationBackend.failed && window.diagnosticsBackend)
                diagnosticsDialog.open()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            Layout.preferredWidth: window.compactWindow ? 192 : 216
            Layout.fillHeight: true
            color: InstallerTheme.sidebar
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 17
                spacing: window.height < 680 ? 4 : 7
                RowLayout {
                    Layout.topMargin: 12
                    Layout.leftMargin: 8
                    spacing: 9
                    Image {
                        Layout.preferredWidth: 29
                        Layout.preferredHeight: 29
                        source: "assets/seqlinux-mark.svg"
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        text: "SeqLinux"
                        color: InstallerTheme.text
                        font.family: InstallerTheme.font
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 15
                    Layout.bottomMargin: 12
                    implicitHeight: 1
                    color: InstallerTheme.border
                }
                Repeater {
                    model: flow.steps
                    AbstractButton {
                        id: navigation
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: window.height < 680 ? 29 : 35
                        enabled: flow.step < 10 && index < flow.step
                        hoverEnabled: true
                        Accessible.name: modelData.title
                        onClicked: flow.visit(index)
                        background: Rectangle {
                            radius: InstallerTheme.radius
                            border.color: navigation.activeFocus ? InstallerTheme.accent
                                                                  : navigation.index === flow.step ? InstallerTheme.border : "transparent"
                            color: navigation.index === flow.step ? InstallerTheme.selected :
                                                                    navigation.hovered
                                                                    ? InstallerTheme.surface : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Rectangle {
                                Layout.leftMargin: 10
                                implicitWidth: 19
                                implicitHeight: 19
                                radius: 10
                                color: navigation.index === flow.step ? InstallerTheme.primary : "transparent"
                                border.color: navigation.index < flow.step ? InstallerTheme.subtle : navigation.index
                                                                             === flow.step
                                                                             ? InstallerTheme.accent :
                                                                               InstallerTheme.border
                                Text {
                                    anchors.centerIn: parent
                                    text: navigation.index < flow.step ? "✓" : navigation.index + 1
                                    color: navigation.index === flow.step ? InstallerTheme.primaryText
                                           : InstallerTheme.subtle
                                    font.pixelSize: 9
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: navigation.modelData.title
                                color: navigation.index === flow.step ? InstallerTheme.text :
                                                                        navigation.index < flow.step
                                                                        ? InstallerTheme.muted :
                                                                          InstallerTheme.subtle
                                font.pixelSize: 12
                                font.weight: navigation.index === flow.step ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                }
                Text {
                    Layout.leftMargin: 10
                    Layout.bottomMargin: 8
                    text: flow.isPreview ? "Design preview" : "Installer · " + Qt.application.version
                    color: InstallerTheme.muted
                    font.pixelSize: 10
                }
            }
        }
        Rectangle {
            Layout.fillHeight: true
            implicitWidth: 1
            color: InstallerTheme.border
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: window.compactWindow ? 20 : 29
            spacing: window.compactWindow ? 12 : 18
            RowLayout {
                Layout.fillWidth: true
                Item {
                    Layout.fillWidth: true
                }
                ActionButton {
                    objectName: "diagnostics-button"
                    visible: window.diagnosticsBackend !== null
                    text: flow.t("Diagnostics", "Диагностика")
                    onClicked: diagnosticsDialog.open()
                }
                ActionButton {
                    objectName: "network-button"
                    visible: window.networkBackend !== null
                    enabled: !flow.backend.running && flow.step < 10
                    text: flow.t("Network & Wi-Fi", "Сеть и Wi-Fi")
                    onClicked: networkDialog.open()
                }
                Rectangle {
                    visible: flow.isPreview
                    implicitWidth: badge.implicitWidth + 20
                    implicitHeight: 25
                    radius: 12
                    color: InstallerTheme.surface
                    border.color: InstallerTheme.border
                    Text {
                        id: badge
                        anchors.centerIn: parent
                        text: flow.t("PREVIEW · NO DISK ACCESS", "ПРОТОТИП · БЕЗ ДОСТУПА К ДИСКАМ")
                        color: InstallerTheme.accent
                        font.pixelSize: 9
                    }
                }
            }
            ScrollView {
                id: scroller
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                rightPadding: 10
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    parent: scroller
                    x: scroller.width - width
                    y: 0
                    width: 6
                    height: scroller.availableHeight
                    policy: ScrollBar.AsNeeded
                    visible: pageViewport.contentHeight > pageViewport.height + 1
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 32
                        radius: 3
                        color: InstallerTheme.border
                    }
                }
                Flickable {
                    id: pageViewport
                    objectName: "page-viewport"
                    contentWidth: width
                    contentHeight: pages.height
                    boundsBehavior: Flickable.StopAtBounds
                    StackLayout {
                        id: pages
                        width: pageViewport.width
                        height: Math.max(pageViewport.height, children[currentIndex]
                                         ? children[currentIndex].implicitHeight : 0)
                        currentIndex: flow.step
                        WelcomePage {
                            controller: flow
                        }
                        LanguagePage {
                            controller: flow
                        }
                        TimezonePage {
                            controller: flow
                        }
                        KeyboardPage {
                            controller: flow
                        }
                        ModePage {
                            controller: flow
                        }
                        DiskPage {
                            controller: flow
                        }
                        DesktopPage {
                            controller: flow
                        }
                        SoftwarePage {
                            controller: flow
                        }
                        UserPage {
                            id: accountPage
                            controller: flow
                        }
                        SummaryPage {
                            controller: flow
                        }
                        ProgressPage {
                            controller: flow
                            reportingAvailable: reportDialog.supported
                            onReportRequested: reportDialog.showReport(true)
                        }
                        FinishPage {
                            controller: flow
                            reportingAvailable: reportDialog.supported
                            onReportRequested: reportDialog.showReport(false)
                        }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: InstallerTheme.border
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.minimumHeight: 40
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: flow.t("Step ", "Шаг ") + (flow.step + 1) + " / " + flow.steps.length
                    color: InstallerTheme.subtle
                    font.pixelSize: 11
                }
                ActionButton {
                    objectName: "reset-preview"
                    visible: flow.isPreview && flow.step === 11
                    text: flow.t("Start again", "Начать заново")
                    onClicked: flow.reset()
                }
                ActionButton {
                    objectName: "back-button"
                    visible: flow.step > 0 && flow.step < 10
                    text: flow.t("Back", "Назад")
                    onClicked: flow.back()
                }
                ActionButton {
                    objectName: "next-button"
                    visible: flow.step !== 10 || (!flow.isPreview && flow.backend.failed)
                    enabled: (flow.step === 11 || flow.canNext || (!flow.isPreview && flow.backend.failed))
                             && !(flow.step === 9 && window.networkBackend && window.networkBackend.state.busy)
                    primary: true
                    text: !flow.isPreview && flow.step === 11 ? flow.t("Restart", "Перезагрузить") :
                          !flow.isPreview && flow.backend.failed ? flow.t("Shut down", "Выключить") :
                                                                                         !flow.isPreview
                                                                                         && flow.step === 9
                                                                                         ? "Install SeqLinux" :
                                                                                           flow.step === 11
                                                                                           ? flow.t("Close preview",
                                                                                                    "Закрыть прототип") :
                                                                                             flow.step === 9
                                                                                             ? flow.t("Simulate installation",
                                                                                                      "Имитировать установку") :
                                                                                               flow.t("Next",
                                                                                                      "Далее")
                    onClicked: {
                        if (!flow.isPreview && flow.step === 11)
                            flow.backend.restart()
                        else if (!flow.isPreview && flow.backend.failed)
                            flow.backend.shutdown()
                        else if (flow.step === 11)
                            window.close()
                        else
                            flow.next()
                    }
                }
            }
        }
    }
    NumberAnimation {
        id: reveal
        target: pages
        property: "opacity"
        from: 0
        to: 1
        duration: 150
    }
    Connections {
        target: flow
        function onStepChanged() {
            pageViewport.contentY = 0
            if (window.animationsEnabled)
                reveal.restart()
        }
    }
}
