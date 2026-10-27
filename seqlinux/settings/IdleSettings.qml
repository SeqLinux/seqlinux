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
        lockTimer.reset()
        displayTimer.reset()
        sleepTimer.reset()
        dirty = false
    }
    Connections {
        target: root.service
        function onDataChanged() {
            root.resetDraft()
        }
    }
    // Load confirmed policy when this page opens, including after shell startup.
    onVisibleChanged: if (visible)
                          service.refresh()
    Component.onCompleted: {
        resetDraft()
        if (visible)
            service.refresh()
    }

    Text {
        Layout.fillWidth: true
        text: "Timers"
        color: Theme.textMuted
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
    Text {
        Layout.fillWidth: true
        text: "After inactivity. Never disables a timer."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    IdleTimerRow {
        id: lockTimer
        objectName: "idle-lock-timer"
        Layout.fillWidth: true
        title: "Lock after"
        minutes: root.lockMinutes
        enabled: root.available
        onEdited: function (value) {
            root.lockMinutes = value
            root.dirty = true
        }
    }
    IdleTimerRow {
        id: displayTimer
        Layout.fillWidth: true
        title: "Screen off after"
        minutes: root.displayMinutes
        enabled: root.available
        onEdited: function (value) {
            root.displayMinutes = value
            root.dirty = true
        }
    }
    IdleTimerRow {
        id: sleepTimer
        Layout.fillWidth: true
        title: "Sleep after"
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
                    title: "Lock before sleep"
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
                    title: "I understand: waking may leave my desktop unlocked"
                })
        valueOverride: root.unlockedSleepAccepted
        backendOwned: true
        onEdited: function (key, value) {
            root.unlockedSleepAccepted = value
        }
    }
    Text {
        Layout.fillWidth: true
        visible: root.lockMinutes === 0 && root.lockBeforeSleep
        text: "Automatic locking is off."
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
            text: root.service.busy ? "Saving…" : "Save"
            enabled: root.available && root.dirty && lockTimer.valid && displayTimer.valid
                     && sleepTimer.valid && (root.lockBeforeSleep || root.unlockedSleepAccepted)
            onClicked: root.service.perform("apply", {
                                                lockMinutes: root.lockMinutes,
                                                displayMinutes: root.displayMinutes,
                                                suspendMinutes: root.suspendMinutes,
                                                lockBeforeSleep: root.lockBeforeSleep
                                            })
        }
        ActionButton {
            text: "Undo"
            enabled: !root.service.busy && root.dirty
            onClicked: root.resetDraft()
        }
    }
}
