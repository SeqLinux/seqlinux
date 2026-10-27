// Schema-driven setting control; emit edits for validation by the settings controller.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../config"

Rectangle {
    id: root
    required property var field
    property var valueOverride: undefined
    // Async device operations display confirmed backend state, not optimistic toggles.
    property bool backendOwned: false
    readonly property var currentValue: valueOverride !== undefined ? valueOverride : Preferences[field.key]
    signal edited(string key, var value)
    implicitHeight: field.kind === "color" ? 195 : field.kind === "range" ? 90 : 72
    radius: Theme.radiusMedium
    color: Theme.surface

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: root.field.title
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: root.field.description || ""
                    visible: text.length > 0
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
            Switch {
                visible: root.field.kind === "bool"
                checked: Boolean(root.currentValue)
                onClicked: {
                    root.edited(root.field.key, checked)
                    if (root.backendOwned)
                        checked = Qt.binding(function () {
                            return Boolean(root.currentValue)
                        })
                }
                indicator: Rectangle {
                    implicitWidth: 40
                    implicitHeight: 22
                    x: parent.leftPadding
                    y: (parent.height - height) / 2
                    radius: 11
                    color: parent.checked ? Theme.accent : Theme.surfaceHover
                    Rectangle {
                        x: parent.parent.checked ? 21 : 3
                        y: 3
                        width: 16
                        height: 16
                        radius: 8
                        color: parent.parent.checked ? "#122016" : Theme.textMuted
                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.animationFast
                            }
                        }
                    }
                }
            }
            ComboBox {
                id: choice
                objectName: "setting-choice"
                visible: root.field.kind === "choice"
                Layout.preferredWidth: 150
                model: root.field.labels || []
                currentIndex: root.field.values ? root.field.values.indexOf(root.currentValue) : 0
                onActivated: root.edited(root.field.key, root.field.values[currentIndex])
                palette {
                    button: Theme.surfaceHover
                    buttonText: Theme.text
                    base: Theme.surface
                    text: Theme.text
                    highlight: Theme.accentSoft
                    highlightedText: Theme.text
                }
                background: Rectangle {
                    radius: Theme.radiusMedium
                    color: Theme.surfaceHover
                    border.width: 1
                    border.color: choice.activeFocus ? Theme.accent : Theme.border
                    implicitHeight: 34
                }
                contentItem: Text {
                    text: choice.displayText
                    leftPadding: 10
                    rightPadding: 24
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    color: Theme.text
                }
                indicator: Text {
                    x: choice.width - width - 10
                    y: (choice.height - height) / 2
                    text: "⌄"
                    color: Theme.accent
                    font.pixelSize: 15
                }
                delegate: ItemDelegate {
                    objectName: "setting-choice-option-" + index
                    width: choice.width
                    height: 36
                    contentItem: Text {
                        text: modelData
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 8
                        color: parent.highlighted ? Theme.accentSoft : Theme.surface
                    }
                    highlighted: choice.highlightedIndex === index
                }
                popup: Popup {
                    y: choice.height + 4
                    width: choice.width
                    padding: 5
                    implicitHeight: Math.min(240, list.contentHeight + 10)
                    background: Rectangle {
                        radius: Theme.radiusMedium
                        color: Theme.panel
                        border.width: 1
                        border.color: Theme.border
                    }
                    contentItem: ListView {
                        id: list
                        clip: true
                        implicitHeight: contentHeight
                        model: choice.popup.visible ? choice.delegateModel : null
                        currentIndex: choice.highlightedIndex
                    }
                }
            }
            Text {
                visible: root.field.kind === "range"
                text: (root.field.key === "opacity" ? Math.round(Number(root.currentValue) * 100) :
                                                      root.currentValue) + (root.field.unit || "")
                color: Theme.accent
                font.family: Theme.uiFont
                font.pixelSize: 12
            }
        }
        Slider {
            id: slider
            visible: root.field.kind === "range"
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            from: root.field.min || 0
            to: root.field.max || 100
            stepSize: root.field.step || 1
            value: root.field.kind === "range" ? Number(root.currentValue) : 0
            onMoved: root.edited(root.field.key, value)
            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + (slider.availableHeight - height) / 2
                width: slider.availableWidth
                height: 5
                radius: 3
                color: Theme.surfaceHover
                Rectangle {
                    width: parent.width * slider.visualPosition
                    height: 5
                    radius: 3
                    color: Theme.accent
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + (slider.availableHeight - height) / 2
                width: 14
                height: 14
                radius: 7
                color: Theme.text
            }
        }
        ColorEditor {
            visible: root.field.kind === "color"
            Layout.fillWidth: true
            onEdited: function (color) {
                root.edited(root.field.key, color)
            }
        }
    }
}
