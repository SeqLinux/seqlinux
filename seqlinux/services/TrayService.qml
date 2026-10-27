import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../config"

Scope {
    id: root

    // Use the SNI application ID, not its volatile D-Bus registration address.
    // Hiding an item affects presentation only; its application keeps running.
    readonly property var items: SystemTray.items.values
    readonly property var hiddenKeys: readHiddenKeys()
    readonly property var visibleItems: items.filter(function (item) {
        return !root.isHidden(item)
    })

    function keyFor(item) {
        // Chromium/Electron reuse generic IDs across unrelated applications.
        // Their human-readable application title is a better persistent identity.
        var title = item.title || item.tooltipTitle
        if (String(item.id).indexOf("chrome_status_icon_") === 0 && title)
            return "title:" + title
        if (item.id)
            return "id:" + item.id
        return title ? "title:" + title : ""
    }

    function labelFor(item) {
        return item.title || item.tooltipTitle || item.id || "Unknown application"
    }

    function readHiddenKeys() {
        try {
            const keys = JSON.parse(Preferences.hiddenTrayItems)
            if (Array.isArray(keys))
                return keys.filter(function (key) {
                    return typeof key === "string"
                })
        } catch (error) {
            console.error("SeqShell tray preferences:", error)
        }
        return []
    }

    function isHidden(item) {
        return hiddenKeys.indexOf(keyFor(item)) >= 0
    }

    function setHidden(key, hidden) {
        if (!key)
            return
        var keys = hiddenKeys.filter(function (item) {
            return item !== key
        })
        if (hidden)
            keys.push(key)
        Preferences.hiddenTrayItems = JSON.stringify(keys)
        Preferences.sync()
    }

    function restoreAll() {
        Preferences.hiddenTrayItems = "[]"
        Preferences.sync()
    }
}
