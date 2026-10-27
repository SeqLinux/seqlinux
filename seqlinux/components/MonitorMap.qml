// Drag changes only a draft; the display transaction applies it later.
pragma ComponentBehavior: Bound
import QtQuick
import "../config"
import "../settings/DisplayGeometry.js" as Geometry

Rectangle {
    id: root
    property var monitors: []
    property string selected: ""
    property bool editable: true
    signal selectedOutput(string output)
    signal moved(string output, int x, int y)
    implicitHeight: 175
    color: Theme.surface
    radius: Theme.radiusMedium
    clip: true
    readonly property var active: monitors.filter(function (m) {
        return !m.disabled
    })
    readonly property var bounds: {
        if (!active.length)
            return {
                x: 0,
                y: 0,
                width: 1,
                height: 1
            }
        const x = Math.min.apply(null, active.map(function (m) {
            return m.x
        }))
        const y = Math.min.apply(null, active.map(function (m) {
            return m.y
        }))
        const right = Math.max.apply(null, active.map(function (m) {
            return m.x + Geometry.size(m).width
        }))
        const bottom = Math.max.apply(null, active.map(function (m) {
            return m.y + Geometry.size(m).height
        }))
        return {
            x: x,
            y: y,
            width: right - x,
            height: bottom - y
        }
    }
    readonly property real factor: Math.max(0.001, Math.min((width - 48) / bounds.width, (height - 38)
                                                            / bounds.height, 0.13))
    readonly property real originX: (width - bounds.width * factor) / 2 - bounds.x * factor
    readonly property real originY: (height - bounds.height * factor) / 2 - bounds.y * factor
    Repeater {
        model: root.active
        Rectangle {
            id: tile
            objectName: "display-" + modelData.name
            required property var modelData
            required property int index
            x: root.originX + modelData.x * root.factor
            y: root.originY + modelData.y * root.factor
            width: Math.max(32, Geometry.size(modelData).width * root.factor - 3)
            height: Math.max(28, Geometry.size(modelData).height * root.factor - 3)
            radius: 8
            z: dragging.pressed ? 2 : 0
            color: root.selected === modelData.name ? Theme.accentSoft : Theme.surfaceHover
            border.width: root.selected === modelData.name ? 2 : 1
            border.color: root.selected === modelData.name ? Theme.accent : Theme.border
            Column {
                anchors.centerIn: parent
                spacing: 3
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.monitors.findIndex(function (m) {
                        return m.name === tile.modelData.name
                    }) + 1
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.modelData.name
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 10
                }
            }
            MouseArea {
                id: dragging
                anchors.fill: parent
                cursorShape: root.editable && root.active.length > 1 ? Qt.OpenHandCursor :
                                                                       Qt.PointingHandCursor

                drag.target: root.editable && root.active.length > 1 ? tile : null
                property real initialX: 0
                property real initialY: 0
                onPressed: {
                    initialX = tile.x
                    initialY = tile.y
                    root.selectedOutput(tile.modelData.name)
                }
                onReleased: {
                    if (Math.abs(tile.x - initialX) + Math.abs(tile.y - initialY) > 2) {
                        const snapped = Geometry.snap(tile.modelData, tile.modelData.x + (tile.x - initialX)
                                                      / root.factor, tile.modelData.y + (tile.y - initialY)
                                                      / root.factor, root.monitors)
                        root.moved(tile.modelData.name, snapped.x, snapped.y)
                    }
                }
            }
        }
    }
}
