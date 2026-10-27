// Per-monitor panel layout. Keep the clock centered independently of side content.
import QtQuick
import Quickshell
import "../config"
import "../components"

PanelWindow {
    id: bar

    required property var systemService
    required property var hyprlandService
    required property var mediaService
    required property var notificationService
    required property var keyboardService
    required property var metricsService
    required property var brightnessService
    required property var trayService
    property bool previewMode: true
    readonly property var hyprMonitor: hyprlandService.monitorFor(screen)

    signal menuRequested
    signal systemAreaRequested
    signal calendarRequested
    signal moduleRequested(string action)

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: previewMode ? 52 : Preferences.barMargin
        left: Preferences.barMargin
        right: Preferences.barMargin
    }
    implicitHeight: Theme.barHeight
    exclusionMode: previewMode ? ExclusionMode.Ignore : ExclusionMode.Normal
    // Normal mode needs an explicit zone; the compositor adds the top margin.
    exclusiveZone: previewMode ? 0 : Theme.barHeight
    color: "transparent"

    SystemClock {
        id: clock
        precision: Preferences.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLarge
        color: Theme.background
        border.width: 1
        border.color: Theme.border

        // Keep the brand outside scrolling/clipped workspace content.
        HoverButton {
            id: logoButton
            anchors {
                left: parent.left
                leftMargin: 8
                verticalCenter: parent.verticalCenter
            }
            width: 34
            height: 34
            tooltip: "SeqLinux menu"
            SeqLogo {
                anchors.centerIn: parent
                width: 18
                height: 18
            }
            onClicked: bar.menuRequested()
        }

        Flickable {
            id: leftViewport
            anchors {
                left: logoButton.right
                leftMargin: 7
                verticalCenter: parent.verticalCenter
            }
            width: Math.min(leftCluster.width, Math.max(0, (bar.width - clockButton.width) / 2
                                                        - logoButton.width - 27))
            height: 36
            contentWidth: leftCluster.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: leftCluster
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7

                Workspaces {
                    visible: Preferences.showWorkspaces
                    monitor: bar.hyprMonitor
                    hyprlandService: bar.hyprlandService
                    anchors.verticalCenter: parent.verticalCenter
                }
                PinnedApps {
                    anchors.verticalCenter: parent.verticalCenter
                    maximumCount: bar.width < 1100 ? 3 : 6
                }
            }
        }

        HoverButton {
            id: clockButton
            anchors.centerIn: parent
            width: clockContent.implicitWidth + 22
            height: 32
            color: mouseArea.containsMouse ? Theme.surfaceHover : Theme.surface

            Row {
                id: clockContent
                anchors.centerIn: parent
                spacing: 7

                Text {
                    text: clock.date.toLocaleTimeString(Qt.locale("en_US"), Preferences.clock24h ? (
                                                                                                       Preferences.clockSeconds
                                                                                                       ? "HH:mm:ss" :
                                                                                                         "HH:mm") :
                                                                                                   (Preferences.clockSeconds
                                                                                                    ? "h:mm:ss AP" :
                                                                                                      "h:mm AP"))
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    renderType: Text.NativeRendering
                }

                Rectangle {
                    visible: Preferences.showDate
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 3
                    radius: 2
                    color: Theme.accent
                }

                Text {
                    visible: Preferences.showDate
                    text: clock.date.toLocaleDateString(Qt.locale("en_US"), "ddd, d MMM")
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }
            }

            tooltip: "Open calendar"
            onClicked: bar.calendarRequested()
        }

        MediaPill {
            anchors {
                right: clockButton.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            mediaService: bar.mediaService
            allowed: Preferences.showMedia && leftCluster.width + logoButton.width + 7 + 285 + 24 < (bar.width
                                                                                                     - clockButton.width)
                     / 2
        }

        // Preserve a visible Control Center entry even when every optional module is hidden.
        HoverButton {
            id: controlsButton
            anchors {
                right: parent.right
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            width: 30
            height: 30
            tooltip: "Control Center"
            Text {
                anchors.centerIn: parent
                text: "󰒓"
                font.family: Theme.iconFont
                font.pixelSize: 15
                color: Theme.textMuted
            }
            onClicked: bar.systemAreaRequested()
        }

        Flickable {
            id: rightViewport
            anchors {
                right: controlsButton.left
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            width: Math.min(rightCluster.width, Math.max(0, (bar.width - clockButton.width) / 2
                                                         - controlsButton.width - 24))
            height: 36
            contentWidth: rightCluster.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: rightCluster
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                SystemTrayArea {
                    id: tray
                    service: bar.trayService
                    panelWindow: bar
                    visible: Preferences.showTray
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: tray.visible && tray.width > 0
                    width: visible ? 1 : 0
                    height: 22
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.border
                }

                SystemIndicators {
                    systemService: bar.systemService
                    notificationService: bar.notificationService
                    keyboardService: bar.keyboardService
                    metricsService: bar.metricsService
                    brightnessService: bar.brightnessService
                    compact: !Preferences.indicatorLabels || bar.width < 1150
                             || SettingsSchema.enabledModuleCount() > 7
                    anchors.verticalCenter: parent.verticalCenter
                    onActionRequested: function (action) {
                        bar.moduleRequested(action)
                    }
                }
            }
        }
    }
}
