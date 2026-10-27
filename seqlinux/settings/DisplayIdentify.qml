pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../config"

Scope {
    id: root
    property bool presented: false
    property var monitors: []
    function numberFor(name) {
        const index = monitors.findIndex(function (monitor) {
            return monitor.name === name
        })
        // IPC can show labels before the on-demand settings backend has loaded.
        return index >= 0 ? index + 1 : Quickshell.screens.findIndex(function (screen) {
            return screen.name === name
        }) + 1
    }
    function show() {
        presented = true
        hide.restart()
    }
    Timer {
        id: hide
        interval: 2200
        onTriggered: root.presented = false
    }
    Variants {
        model: root.presented ? Quickshell.screens : []
        PanelWindow {
            id: window
            required property var modelData
            screen: modelData
            implicitWidth: 200
            implicitHeight: 125
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "seqshell-display-identify"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusLarge
                color: Theme.panel
                border.width: 2
                border.color: Theme.accent
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.numberFor(window.modelData.name)
                        color: Theme.accent
                        font.pixelSize: 44
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: window.modelData.name
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 14
                    }
                }
            }
        }
    }
}
