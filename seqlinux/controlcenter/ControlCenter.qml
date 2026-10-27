// Quick controls only; delegate detailed editors to separate popup/settings pages.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../components"

PanelWindow {
    id: center

    required property var systemService
    required property var brightnessService
    required property var dndService
    property bool presented: false
    property bool windowVisible: false
    property var targetScreen: null
    property bool previewMode: true
    signal settingsRequested(var requestedScreen, string section)
    signal deviceMenuRequested(var requestedScreen, string page)

    screen: targetScreen || Quickshell.screens[0]
    visible: windowVisible
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true
    color: "transparent"
    WlrLayershell.namespace: "seqshell-control-center"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: windowVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function show(requestedScreen) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        windowVisible = true
        presented = true
        brightnessService.refresh()
        dndService.refresh()
        Qt.callLater(function () {
            keyboardSink.forceActiveFocus()
        })
    }

    function close() {
        if (!windowVisible)
            return
        presented = false
        closeTimer.restart()
    }

    function toggle(requestedScreen) {
        if (windowVisible && presented)
            close()
        else
            show(requestedScreen)
    }

    function openSettings(section) {
        close()
        settingsRequested(targetScreen, section)
    }
    function openDeviceMenu(page) {
        close()
        deviceMenuRequested(targetScreen, page)
    }

    Timer {
        id: closeTimer
        interval: Theme.animationNormal
        onTriggered: center.windowVisible = false
    }
    Item {
        id: keyboardSink
        focus: true
        Keys.onEscapePressed: center.close()
    }

    Rectangle {
        anchors.fill: parent
        color: "#35050706"
        opacity: center.presented ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: center.close()
        }
    }

    Rectangle {
        id: card
        anchors {
            top: parent.top
            right: parent.right
            topMargin: (center.previewMode ? 52 : Preferences.barMargin) + Theme.barHeight + 10
            rightMargin: Preferences.barMargin
        }
        width: Math.max(300, Math.min(430, center.width - 20))
        height: Math.max(300, Math.min(440, center.height - anchors.topMargin - 10))
        clip: true
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: center.presented ? 1 : 0
        scale: center.presented ? 1 : 0.96
        transformOrigin: Item.TopRight
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animationSlow
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: function (mouse) {
                mouse.accepted = true
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "Control Center"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: new Date().toLocaleDateString(Qt.locale("en_US"), "dddd, d MMMM")
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                    }
                }
                HoverButton {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    color: mouseArea.containsMouse ? Theme.surfaceHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: Theme.textMuted
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                    }
                    onClicked: center.openSettings("appearance")
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                QuickToggle {
                    Layout.fillWidth: true
                    icon: systemService.networkConnected ? "󰖩" : "󰖪"
                    title: "Wi-Fi"
                    subtitle: systemService.networkConnected ? systemService.networkName : (
                                                                   systemService.wifiEnabled
                                                                   ? "Not connected" : "Off")
                    checked: systemService.wifiEnabled
                    available: systemService.wifiAvailable
                    settingsAvailable: true
                    onClicked: if (available)
                                   systemService.toggleWifi()
                    onSettingsClicked: center.openDeviceMenu("network")
                }
                QuickToggle {
                    Layout.fillWidth: true
                    icon: systemService.bluetoothEnabled ? "󰂯" : "󰂲"
                    title: "Bluetooth"
                    subtitle: !systemService.bluetoothAvailable ? "Unavailable" :
                                                                  systemService.bluetoothConnectedCount > 0
                                                                  ? systemService.bluetoothConnectedCount
                                                                    + " connected" : (
                                                                        systemService.bluetoothEnabled ? "On" :
                                                                                                         "Off")
                    checked: systemService.bluetoothEnabled
                    available: systemService.bluetoothAvailable
                    settingsAvailable: true
                    onClicked: if (available)
                                   systemService.toggleBluetooth()
                    onSettingsClicked: center.openDeviceMenu("bluetooth")
                }
                QuickToggle {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    icon: dndService.enabled ? "󰂛" : "󰂚"
                    title: "Do Not Disturb"
                    subtitle: dndService.available ? (dndService.enabled ? "Notifications paused" :
                                                                           "Notifications allowed") :
                                                     "SwayNC unavailable"
                    checked: dndService.enabled
                    available: dndService.available
                    settingsAvailable: true
                    onClicked: if (available)
                                   dndService.toggle()
                    onSettingsClicked: center.openSettings("notifications")
                }
            }

            ValueSlider {
                Layout.fillWidth: true
                icon: systemService.muted ? "󰖁" : "󰕾"
                title: "Volume"
                detail: systemService.audioDevice
                value: systemService.volume
                available: systemService.audioAvailable
                settingsAvailable: true
                onValueEdited: function (value) {
                    systemService.setVolume(value)
                }
                onSettingsClicked: center.openDeviceMenu("sound")
            }

            ValueSlider {
                visible: brightnessService.available
                Layout.fillWidth: true
                icon: "󰃠"
                title: "Brightness"
                detail: brightnessService.deviceName
                value: brightnessService.value
                available: brightnessService.available
                settingsAvailable: true
                onValueEdited: function (value) {
                    brightnessService.setValue(value)
                }
                onSettingsClicked: center.openSettings("osd")
            }
        }
    }
}
