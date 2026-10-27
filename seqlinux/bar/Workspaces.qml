// Workspace buttons are projections of the compositor's state, not a separate model.
import QtQuick
import "../config"
import "../components"

Row {
    id: root

    required property var monitor
    required property var hyprlandService
    spacing: 3

    Repeater {
        model: root.hyprlandService.workspaces

        delegate: HoverButton {
            id: workspaceButton

            required property var modelData
            readonly property bool belongsHere: modelData.id > 0 && (modelData.monitor === null
                                                                     || root.monitor === null
                                                                     || modelData.monitor === root.monitor)

            visible: belongsHere
            width: visible ? (modelData.active ? 32 : 24) : 0
            height: 30
            radius: 10
            active: modelData.active
            color: modelData.active ? Theme.accent : modelData.urgent ? Theme.warning : mouseArea.containsMouse
                                                                        ? Theme.surfaceHover : "transparent"

            Behavior on width {
                NumberAnimation {
                    duration: Theme.animationNormal
                    easing.type: Easing.OutCubic
                }
            }

            Text {
                anchors.centerIn: parent
                text: workspaceButton.modelData.name
                color: workspaceButton.modelData.active ? "#0d160f" : Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.weight: Font.DemiBold
                renderType: Text.NativeRendering
            }

            onClicked: root.hyprlandService.activateWorkspace(modelData)
        }
    }
}
