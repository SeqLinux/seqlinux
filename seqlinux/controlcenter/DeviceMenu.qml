// Compact device popups share the same views and backends as Settings.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../config"
import "../components"
import "../settings"

PanelWindow {
    id: root
    required property var systemService
    required property var networkService
    required property var bluetoothService
    property var targetScreen: null
    property string page: "sound"
    property bool presented: false
    property bool previewMode: true
    signal settingsRequested(var requestedScreen, string section)
    screen: targetScreen || Quickshell.screens[0]
    visible: presented && !bluetoothService.prompt
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "seqshell-devices"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: if (visible)
                          Qt.callLater(function () {
                              keyboard.forceActiveFocus()
                          })
    function show(requestedScreen, requestedPage) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        page = requestedPage
        presented = true
        scroll.contentY = 0
        Qt.callLater(function () {
            keyboard.forceActiveFocus()
        })
    }
    function close() {
        presented = false
    }
    Item {
        id: keyboard
        Keys.onEscapePressed: root.close()
    }
    Rectangle {
        anchors.fill: parent
        color: "#35050706"
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }
    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            topMargin: (root.previewMode ? 52 : Preferences.barMargin) + Theme.barHeight + 10
            rightMargin: Preferences.barMargin
        }
        width: Math.min(460, root.width - 24)
        height: Math.min(600, root.height - anchors.topMargin - 12)
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        MouseArea {
            anchors.fill: parent
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.page === "sound" ? "Sound" : root.page === "bluetooth" ? "Bluetooth" :
                                                                                        "Internet & Wi-Fi"

                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                }
                ActionButton {
                    text: "Settings"
                    onClicked: {
                        root.close()
                        root.settingsRequested(root.targetScreen, root.page)
                    }
                }
                ActionButton {
                    text: "×"
                    onClicked: root.close()
                }
            }
            Flickable {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: content.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: content
                    width: scroll.width - 10
                    SoundSettings {
                        visible: root.presented && root.page === "sound"
                        Layout.fillWidth: true
                        service: root.systemService
                    }
                    NetworkSettings {
                        visible: root.presented && root.page === "network"
                        Layout.fillWidth: true
                        service: root.networkService
                    }
                    BluetoothSettings {
                        visible: root.presented && root.page === "bluetooth"
                        Layout.fillWidth: true
                        service: root.bluetoothService
                    }
                }
            }
        }
    }
}
