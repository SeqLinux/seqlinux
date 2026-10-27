// Present filtered SNI items and delegate application actions to the native tray API.
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../config"
import "../components"

Row {
    id: root
    required property var service
    required property var panelWindow
    spacing: 2

    Repeater {
        model: root.service.visibleItems

        delegate: HoverButton {
            id: trayButton
            required property var modelData

            width: 30
            height: 30
            tooltip: root.service.labelFor(modelData)

            IconImage {
                anchors.centerIn: parent
                implicitSize: 17
                source: modelData.icon
            }

            function openMenu() {
                if (!modelData.hasMenu)
                    return
                var position = mapToItem(root.panelWindow.contentItem, 0, height)
                modelData.display(root.panelWindow, position.x, position.y)
            }

            onClicked: modelData.onlyMenu ? openMenu() : modelData.activate()
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: trayButton.openMenu()
                onWheel: function (wheel) {
                    trayButton.modelData.scroll(wheel.angleDelta.y, false)
                }
            }
        }
    }
}
