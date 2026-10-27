// Render the ordered module registry and forward actions to the composition root.
import QtQuick
import "../config"
import "../components"

Row {
    id: root
    required property var systemService
    required property var notificationService
    required property var keyboardService
    required property var metricsService
    required property var brightnessService
    property bool compact: false
    signal actionRequested(string action)
    spacing: Preferences.panelSpacing
    function module(id) {
        return SettingsSchema.moduleById(id)
    }
    function available(id) {
        var spec = module(id)
        if (!spec || !Preferences[spec.key])
            return false
        if (id === "bluetooth")
            return systemService.bluetoothAvailable
        if (id === "volume")
            return systemService.audioAvailable
        if (id === "microphone")
            return systemService.microphoneAvailable
        if (id === "battery")
            return systemService.batteryAvailable
        if (id === "brightness")
            return brightnessService.available
        return true
    }
    function icon(id) {
        if (id === "network")
            return systemService.networkConnected ? "󰖩" : "󰖪"
        if (id === "volume")
            return systemService.muted ? "󰖁" : "󰕾"
        if (id === "microphone")
            return systemService.microphoneMuted ? "󰍭" : "󰍬"
        if (id === "battery")
            return systemService.batteryCharging ? "󰂄" : "󰁹"
        if (id === "notifications")
            return notificationService.dnd ? "󰂛" : "󰂚"
        return module(id) ? module(id).icon : ""
    }
    function label(id) {
        if (id === "keyboard")
            return keyboardService.activeCode.toUpperCase()
        if (id === "cpu")
            return metricsService.cpuPercent + "%"
        if (id === "memory")
            return metricsService.memoryPercent + "%"
        if (id === "notifications")
            return notificationService.count > 0 ? String(notificationService.count) : ""
        if (compact)
            return ""
        if (id === "network")
            return systemService.networkConnected ? systemService.networkName.slice(0, 18) : "Offline"
        if (id === "volume")
            return systemService.muted ? "Muted" : Math.round(systemService.volume * 100) + "%"
        if (id === "microphone")
            return systemService.microphoneMuted ? "Muted" : Math.round(systemService.microphoneVolume * 100)
                                                   + "%"
        if (id === "battery")
            return systemService.batteryPercent + "%"
        if (id === "brightness")
            return Math.round(brightnessService.value * 100) + "%"
        return ""
    }
    Repeater {
        model: SettingsSchema.orderedModules().map(function (module) {
            return module.id
        })
        delegate: StatusPill {
            required property string modelData
            visible: root.available(modelData)
            tooltip: root.module(modelData) ? root.module(modelData).title : ""
            icon: root.icon(modelData)
            label: root.label(modelData)
            contentColor: modelData === "notifications" && root.notificationService.count > 0 ? Theme.accent :
                                                                                                Theme.text
            onClicked: root.actionRequested(modelData)
        }
    }
}
