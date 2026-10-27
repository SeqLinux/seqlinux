import QtQuick
import Quickshell
import "../config"

Scope {
    id: root
    required property var notificationAppearance

    // Validate both graphical controls and IPC against the same settings schema.
    function update(key, value) {
        if (key === "lockWallpaper") {
            if (typeof value !== "string" || !value.startsWith("file:///") || value.length > 4096)
                return false
        } else if (key === "moduleOrder") {
            const order = value.split(",")
            const expected = SettingsSchema.modules.map(function (item) {
                return item.id
            })
            if (order.length !== expected.length || expected.some(function (id) {
                return order.filter(function (item) {
                    return item === id
                }).length !== 1
            }))
                return false
        } else if (key === "pinnedApps" || key === "hiddenTrayItems") {
            try {
                const items = JSON.parse(value)
                const limit = key === "pinnedApps" ? 6 : 256
                if (!Array.isArray(items) || items.length > limit || items.some(function (item) {
                    return typeof item !== "string" || item.length === 0 || item.length > 512 || (key === "pinnedApps" &&
                                                                                                  !DesktopEntries.byId(
                                                                                                      item))
                }))
                    return false
                value = JSON.stringify(items.filter(function (item, index) {
                    return items.indexOf(item) === index
                }))
            } catch (error) {
                return false
            }
        } else {
            const field = SettingsSchema.fieldByKey(key)
            if (!field)
                return false
            if (field.kind === "color" && !/^#[0-9a-fA-F]{6}$/.test(value))
                return false
            if (field.kind === "bool" && typeof value !== "boolean")
                return false
            if (field.kind === "choice" && field.values.indexOf(value) < 0)
                return false
            if (field.kind === "range") {
                if (typeof value !== "number" || !isFinite(value))
                    return false
                value = Math.max(field.min, Math.min(field.max, value))
                if (field.key !== "opacity")
                    value = Math.round(value)
            }
        }
        Preferences[key] = value
        Preferences.sync()
        if (["accent", "backgroundColor", "opacity", "cornerRadius", "fontFamily", "animations", "barHeight",
             "barMargin"].indexOf(key) >= 0 || key.indexOf("notification") === 0) {
            appearanceDelay.restart()
        }
        return true
    }

    function reset() {
        Preferences.reset()
        appearanceDelay.restart()
    }

    // Coalesce slider changes instead of rewriting notification CSS on every move.
    Timer {
        id: appearanceDelay
        interval: 350
        onTriggered: root.notificationAppearance.apply()
    }
}
