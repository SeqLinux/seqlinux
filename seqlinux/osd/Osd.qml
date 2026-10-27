// Transient indicator view; OsdController owns its value, monitor and lifetime.
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../config"

PanelWindow {
    id: osd

    required property var controller
    property bool presented: false
    property bool windowVisible: false

    screen: controller.targetScreen || Quickshell.screens[0]
    visible: windowVisible
    anchors {
        bottom: !Preferences.osdTop
        top: Preferences.osdTop
    }
    margins.bottom: Preferences.osdTop ? 0 : Preferences.osdMargin
    margins.top: Preferences.osdTop ? Preferences.osdMargin : 0
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    implicitWidth: 290
    implicitHeight: 68
    color: "transparent"

    Connections {
        target: osd.controller
        function onSerialChanged() {
            closeTimer.stop()
            osd.windowVisible = true
            osd.presented = true
            hideTimer.restart()
        }
    }

    Timer {
        id: hideTimer
        interval: Preferences.osdDuration
        onTriggered: {
            osd.presented = false
            closeTimer.start()
        }
    }
    Timer {
        id: closeTimer
        interval: Theme.animationNormal
        onTriggered: osd.windowVisible = false
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: osd.presented ? 1 : 0
        scale: osd.presented ? 1 : 0.94
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animationNormal
                easing.type: Easing.OutCubic
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            Text {
                text: osd.controller.icon
                color: Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 20
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 7
                Text {
                    text: osd.controller.label
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    radius: 3
                    color: Theme.surfaceHover
                    Rectangle {
                        width: parent.width * osd.controller.value
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }
                }
            }
        }
    }
}
