import QtQuick
import QtQuick.Layouts
import "../components"
import "../config"

ColumnLayout {
    id: root
    required property var service
    property int lockMinutes: 5
    property int displayMinutes: 10
    property int suspendMinutes: 0
    property bool lockBeforeSleep: true
    property bool unlockedSleepAccepted: false
    property bool dirty: false
    readonly property bool available: service.data.available === true && !service.busy
    spacing: 8

    function resetDraft() {
        lockMinutes = service.data.lockMinutes === undefined ? 5 : service.data.lockMinutes
        displayMinutes = service.data.displayMinutes === undefined ? 10 : service.data.displayMinutes
        suspendMinutes = service.data.suspendMinutes || 0
        lockBeforeSleep = service.data.lockBeforeSleep !== false
        unlockedSleepAccepted = false
        dirty = false
    }
    Connections {
        target: root.service
        function onDataChanged() {
            root.resetDraft()
        }
    }
    Component.onCompleted: resetDraft()

    Text {
        Layout.fillWidth: true
        text: "INACTIVITY TIMERS"
        color: Theme.textMuted
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
    Text {
        Layout.fillWidth: true
        text: "Minutes since your last input. Set a timer to 0 (Never) to disable that action. Timers are independent; manual Lock always remains available."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    IdleTimerRow {
        Layout.fillWidth: true
        title: "Automatically lock"
        minutes: root.lockMinutes
        enabled: root.available
        onEdited: function (value) {
            root.lockMinutes = value
            root.dirty = true
        }
    }
    IdleTimerRow {
        Layout.fillWidth: true
        title: "Turn off displays"
        minutes: root.displayMinutes
        enabled: root.available
        onEdited: function (value) {
            root.displayMinutes = value
            root.dirty = true
        }
    }
    IdleTimerRow {
        Layout.fillWidth: true
        title: "Automatically suspend"
        minutes: root.suspendMinutes
        enabled: root.available
        onEdited: function (value) {
            root.suspendMinutes = value
            root.dirty = true
        }
    }
    SettingRow {
        Layout.fillWidth: true
        enabled: root.available
        field: ({
                    key: "idleLockBeforeSleep",
                    kind: "bool",
                    title: "Lock before sleep",
                    description: "Recommended: require your password after waking."
                })
        valueOverride: root.lockBeforeSleep
        backendOwned: true
        onEdited: function (key, value) {
            root.lockBeforeSleep = value
            root.unlockedSleepAccepted = false
            root.dirty = true
        }
    }
    SettingRow {
        Layout.fillWidth: true
        visible: !root.lockBeforeSleep
        field: ({
                    key: "idleRiskAccepted",
                    kind: "bool",
                    title: "I understand: waking may expose my desktop",
                    description: "This never unlocks an already locked session."
                })
        valueOverride: root.unlockedSleepAccepted
        backendOwned: true
        onEdited: function (key, value) {
            root.unlockedSleepAccepted = value
        }
    }
    Text {
        Layout.fillWidth: true
        visible: root.lockMinutes === 0 || !root.lockBeforeSleep
        text: "Warning: disabled automatic locking leaves your apps and files accessible when you step away."
        wrapMode: Text.Wrap
        color: Theme.warning
        font.pixelSize: 12
    }
    Text {
        Layout.fillWidth: true
        text: root.service.data.reason || ""
        visible: text.length > 0
        color: Theme.warning
        wrapMode: Text.Wrap
    }
    RowLayout {
        ActionButton {
            objectName: "idle-apply"
            text: root.service.busy ? "Applying…" : "Apply timers"
            enabled: root.available && root.dirty && (root.lockBeforeSleep || root.unlockedSleepAccepted)
            onClicked: root.service.perform("apply", {
                                                lockMinutes: root.lockMinutes,
                                                displayMinutes: root.displayMinutes,
                                                suspendMinutes: root.suspendMinutes,
                                                lockBeforeSleep: root.lockBeforeSleep
                                            })
        }
        ActionButton {
            text: "Undo edits"
            enabled: !root.service.busy && root.dirty
            onClicked: root.resetDraft()
        }
    }
    Text {
        Layout.fillWidth: true
        text: "Apply saves a backup and restarts only Hypridle on this display. Existing custom Hypridle configurations are preserved. Closing Settings without Apply keeps your current timers."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: 11
    }
}
