// Common interaction surface; visual timing comes from the shared theme.
import QtQuick
import QtQuick.Controls
import "../config"

Rectangle {
    id: root

    property alias mouseArea: mouse
    property bool active: false
    property string tooltip: ""
    ToolTip.visible: tooltip.length > 0 && mouse.containsMouse
    ToolTip.delay: 600
    ToolTip.text: tooltip
    signal clicked

    color: mouse.pressed ? Theme.surfacePressed : active ? Theme.accentSoft : mouse.containsMouse
                                                           ? Theme.surfaceHover : "transparent"
    radius: Theme.radiusMedium
    scale: mouse.pressed ? 0.96 : 1

    Behavior on color {
        ColorAnimation {
            duration: Theme.animationFast
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Theme.animationFast
            easing.type: Easing.OutCubic
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
