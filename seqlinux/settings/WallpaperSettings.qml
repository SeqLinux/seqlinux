pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    required property var displayService
    property string selectedPath: ""
    property string selectedUrl: ""
    property string output: ""
    property string resize: "crop"
    spacing: 8
    function chooseImage() {
        picker.open()
    }
    function closeDialog() {
        picker.close()
    }
    onVisibleChanged: if (visible) {
                          service.refresh()
                          displayService.refresh()
                      }
    Text {
        Layout.fillWidth: true
        text: root.service.data.current || ""
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
    SettingRow {
        Layout.fillWidth: true
        valueOverride: root.output
        field: ({
                    key: "output",
                    title: "Display",
                    kind: "choice",
                    labels: ["All displays"].concat((root.displayService.data.monitors || []).map(function (
                        m) {
                        return m.name
                    })),
                    values: [""].concat((root.displayService.data.monitors || []).map(function (m) {
                        return m.name
                    }))
                })
        onEdited: function (key, value) {
            root.output = value
        }
    }
    SettingRow {
        Layout.fillWidth: true
        valueOverride: root.resize
        field: ({
                    key: "resize",
                    title: "Image fit",
                    kind: "choice",
                    labels: ["Fill / crop", "Fit", "Stretch", "Original size"],
                    values: ["crop", "fit", "stretch", "no"]
                })
        onEdited: function (key, value) {
            root.resize = value
        }
    }
    RowLayout {
        ActionButton {
            text: "Choose image…"
            onClicked: picker.open()
        }
        ActionButton {
            text: "Apply wallpaper"
            enabled: root.selectedPath.length > 0 && !root.service.busy
            onClicked: root.service.perform("apply", {
                                                path: root.selectedPath,
                                                output: root.output,
                                                resize: root.resize
                                            })
        }
    }
    ImageBrowser {
        id: picker
        Layout.fillWidth: true
        onChosen: function (url) {
            root.selectedPath = url
            root.selectedUrl = url
        }
    }
    Text {
        Layout.fillWidth: true
        text: root.selectedPath
        wrapMode: Text.WrapAnywhere
        color: Theme.accent
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
    Image {
        visible: root.selectedUrl.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 170
        source: root.selectedUrl
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: root.service.data.images || []
            HoverButton {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 105
                active: root.selectedPath === modelData.path
                tooltip: modelData.name
                Image {
                    anchors.fill: parent
                    anchors.margins: 5
                    source: parent.modelData.url
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 250
                    sourceSize.height: 140
                }
                onClicked: {
                    root.selectedPath = modelData.path
                    root.selectedUrl = modelData.url
                }
            }
        }
    }
}
