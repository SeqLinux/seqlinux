pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"
import "DisplayGeometry.js" as Geometry

ColumnLayout {
    id: root
    required property var service
    signal identifyRequested
    property var draft: []
    property string output: ""
    property string reference: ""
    property bool dirty: false
    property bool advanced: false
    property real now: Date.now()
    readonly property var selected: draft.find(function (m) {
        return m.name === root.output
    }) || null
    readonly property var pending: service.data.pending || null
    readonly property var peers: draft.filter(function (m) {
        return m.name !== root.output && !m.disabled
    })
    readonly property var resolutions: selected ? Array.from(new Set((selected.availableModes || []).map(
                                                                         function (mode) {
                                                                             return mode.split("@")[0]
                                                                         }))) : []
    readonly property string resolution: selected ? selected.mode.split("@")[0] : "preferred"
    readonly property var refreshModes: selected ? (selected.availableModes || []).filter(function (mode) {
        return mode.split("@")[0] === root.resolution
    }) : []
    readonly property var scales: selected ? Geometry.validScales(selected) : []
    spacing: 8
    function resetDraft() {
        draft = (service.data.monitors || []).map(Geometry.fromMonitor)
        if (!draft.some(function (m) {
            return m.name === root.output
        }))
            output = draft.length ? draft[0].name : ""
        dirty = false
    }
    function edit(name, values) {
        draft = draft.map(function (m) {
            return m.name === name ? Object.assign({}, m, values) : m
        })
        dirty = true
    }
    function arrange(side) {
        const peer = peers.find(function (m) {
            return m.name === root.reference
        }) || peers[0]
        if (selected && peer)
            edit(output, Geometry.position(selected, peer, side))
    }
    onVisibleChanged: if (visible)
                          service.refresh()
    Connections {
        target: root.service
        function onDataChanged() {
            root.resetDraft()
            if (root.pending)
                expiry.restart()
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: !!root.pending && root.visible
        onTriggered: root.now = Date.now()
    }
    Timer {
        id: expiry
        interval: 21000
        onTriggered: root.service.refresh()
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            text: "Identify"
            enabled: root.draft.length > 0
            onClicked: root.identifyRequested()
        }
        ActionButton {
            text: "Preview changes"
            enabled: root.dirty && !root.pending && !root.service.busy
            onClicked: root.service.perform("preview", {
                                                layout: Geometry.payload(root.draft)
                                            })
        }
        ActionButton {
            text: "Reset draft"
            enabled: root.dirty && !root.pending
            onClicked: root.resetDraft()
        }
    }
    RowLayout {
        visible: !!root.pending
        Layout.fillWidth: true
        Text {
            text: root.pending ? "Revert in " + Math.max(0, Math.ceil((root.pending.deadline - root.now)
                                                                      / 1000)) + " s" : ""
            color: Theme.warning
            font.pixelSize: 12
        }
        ActionButton {
            text: "Keep"
            enabled: !root.service.busy
            onClicked: root.service.perform("confirm", {})
        }
        ActionButton {
            text: "Revert"
            enabled: !root.service.busy
            onClicked: root.service.perform("revert", {})
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.draft.filter(function (m) {
            return !m.disabled
        }).length > 1 ? "Drag displays to arrange them. Edges snap together; nothing changes until Preview." :
                        "Select a display below. Connect another display to arrange your desktop."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    MonitorMap {
        objectName: "display-map"
        Layout.fillWidth: true
        monitors: root.draft
        selected: root.output
        editable: !root.pending
        onSelectedOutput: function (name) {
            root.output = name
        }
        onMoved: function (name, x, y) {
            root.edit(name, {
                          x: x,
                          y: y
                      })
        }
    }
    SettingRow {
        Layout.fillWidth: true
        valueOverride: root.output
        field: ({
                    key: "output",
                    title: "Display",
                    kind: "choice",
                    labels: root.draft.map(function (m) {
                        return m.name + (m.disabled ? " · disabled" : "")
                    }),
                    values: root.draft.map(function (m) {
                        return m.name
                    })
                })
        onEdited: function (key, value) {
            root.output = value
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.selected ? root.selected.description || root.selected.name : "No connected displays"
        color: Theme.textMuted
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    ColumnLayout {
        visible: root.peers.length > 0
        Layout.fillWidth: true
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.peers.some(function (m) {
                return m.name === root.reference
            }) ? root.reference : root.peers.length ? root.peers[0].name : ""
            field: ({
                        key: "relative",
                        title: "Arrange relative to",
                        kind: "choice",
                        labels: root.peers.map(function (m) {
                            return m.name
                        }),
                        values: root.peers.map(function (m) {
                            return m.name
                        })
                    })
            onEdited: function (key, value) {
                root.reference = value
            }
        }
        RowLayout {
            enabled: !root.pending
            ActionButton {
                text: "← Left"
                onClicked: root.arrange("left")
            }
            ActionButton {
                text: "Right →"
                onClicked: root.arrange("right")
            }
            ActionButton {
                text: "Above"
                onClicked: root.arrange("above")
            }
            ActionButton {
                text: "Below"
                onClicked: root.arrange("below")
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        enabled: !!root.selected && !root.pending && !root.service.busy
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.resolution
            field: ({
                        key: "resolution",
                        title: "Resolution",
                        kind: "choice",
                        labels: ["Recommended"].concat(root.resolutions),
                        values: ["preferred"].concat(root.resolutions)
                    })
            onEdited: function (key, value) {
                const mode = value === "preferred" ? "preferred" : root.selected.availableModes.find(function (
                    mode) {
                    return mode.split("@")[0] === value
                })
                const valid = Geometry.validScales(Object.assign({}, root.selected, {
                                                                     mode: mode
                                                                 }))
                root.edit(root.output, {
                              mode: mode,
                              scale: valid.indexOf(root.selected.scale) >= 0 ? root.selected.scale : valid[0]
                                                                               || 1
                          })
            }
        }
        SettingRow {
            visible: root.resolution !== "preferred"
            Layout.fillWidth: true
            valueOverride: root.selected ? root.selected.mode : ""
            field: ({
                        key: "refresh",
                        title: "Refresh rate",
                        kind: "choice",
                        labels: root.refreshModes.map(function (mode) {
                            return mode.split("@")[1]
                        }),
                        values: root.refreshModes
                    })
            onEdited: function (key, value) {
                root.edit(root.output, {
                              mode: value
                          })
            }
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.selected ? root.selected.scale : 1
            field: ({
                        key: "scale",
                        title: "Scale",
                        kind: "choice",
                        labels: root.scales.map(function (scale) {
                            return Math.round(scale * 100) + "%"
                        }),
                        values: root.scales
                    })
            onEdited: function (key, value) {
                root.edit(root.output, {
                              scale: value
                          })
            }
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.selected ? root.selected.transform : 0
            field: ({
                        key: "rotation",
                        title: "Orientation",
                        kind: "choice",
                        labels: ["Landscape", "Portrait", "Landscape 180°", "Portrait 270°", "Flipped",
                            "Flipped 90°", "Flipped 180°", "Flipped 270°"],
                        values: [0, 1, 2, 3, 4, 5, 6, 7]
                    })
            onEdited: function (key, value) {
                root.edit(root.output, {
                              transform: value
                          })
            }
        }
        SettingRow {
            Layout.fillWidth: true
            valueOverride: root.selected ? !root.selected.disabled : false
            enabled: root.selected && (root.selected.disabled || root.draft.filter(function (m) {
                return !m.disabled
            }).length > 1)
            field: ({
                        key: "enabled",
                        title: "Use this display",
                        kind: "bool",
                        description: "The last active display is protected."
                    })
            onEdited: function (key, value) {
                root.edit(root.output, {
                              disabled: !value
                          })
            }
        }
        ActionButton {
            text: root.advanced ? "Hide advanced position" : "Advanced position…"
            onClicked: root.advanced = !root.advanced
        }
        RowLayout {
            visible: root.advanced
            InputField {
                Layout.fillWidth: true
                placeholderText: "X"
                text: root.selected ? String(root.selected.x) : "0"
                validator: IntValidator {
                    bottom: -16000
                    top: 16000
                }
                onEditingFinished: if (acceptableInput)
                                       root.edit(root.output, {
                                                     x: Number(text)
                                                 })
            }
            InputField {
                Layout.fillWidth: true
                placeholderText: "Y"
                text: root.selected ? String(root.selected.y) : "0"
                validator: IntValidator {
                    bottom: -16000
                    top: 16000
                }
                onEditingFinished: if (acceptableInput)
                                       root.edit(root.output, {
                                                     y: Number(text)
                                                 })
            }
        }
    }
}
