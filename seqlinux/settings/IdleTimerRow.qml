// Presets cover common choices; custom input uses plain integer minutes.
import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    required property string title
    property int minutes: 0
    property bool customMode: false
    readonly property var presets: [0, 1, 5, 10, 15, 30, 60]
    readonly property bool valid: !custom.visible || custom.acceptableInput
    signal edited(int value)
    spacing: 6

    function reset() {
        customMode = false
        custom.text = String(minutes)
    }

    SettingRow {
        objectName: "idle-preset"
        Layout.fillWidth: true
        field: ({
                    key: "idlePreset",
                    title: root.title,
                    kind: "choice",
                    labels: ["Never", "1 min", "5 min", "10 min", "15 min", "30 min", "1 hour", "Custom…"],
                    values: [0, 1, 5, 10, 15, 30, 60, -1]
                })
        valueOverride: root.customMode || root.presets.indexOf(root.minutes) < 0 ? -1 : root.minutes
        backendOwned: true
        onEdited: function (key, value) {
            root.customMode = value === -1
            if (value !== -1)
                root.edited(value)
            else
                Qt.callLater(function () {
                    custom.forceActiveFocus()
                })
        }
    }
    InputField {
        id: custom
        objectName: "idle-custom-minutes"
        Layout.fillWidth: true
        visible: root.customMode || root.presets.indexOf(root.minutes) < 0
        text: String(root.minutes)
        placeholderText: "Minutes (0–1440)"
        inputMethodHints: Qt.ImhDigitsOnly
        validator: IntValidator {
            bottom: 0
            top: 1440
        }
        onTextEdited: if (acceptableInput)
                          root.edited(Number(text))
    }
    onMinutesChanged: custom.text = String(minutes)
}
