// Generate matching SwayNC appearance atomically while preserving unrelated settings.
import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Scope {
    id: root
    property string status: "Appearance and settings apply automatically."
    property bool failed: false
    property int pendingWrites: 0
    property bool previewMode: true
    readonly property string configDirectory: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME")
                                              + "/.config"

    function apply() {
        if (pendingWrites > 0) {
            retry.restart()
            return
        }
        try {
            var source = config.text().trim()
            var data = source.length > 0 ? JSON.parse(source) : {}
            data["positionX"] = Preferences.notificationPosition
            data["positionY"] = "top"
            data["timeout"] = Preferences.notificationTimeout
            data["timeout-low"] = Preferences.notificationTimeout
            data["timeout-critical"] = 0
            data["notification-window-width"] = Preferences.notificationWidth
            data["control-center-width"] = Preferences.notificationWidth + 40
            data["notification-grouping"] = Preferences.notificationGrouping
            data["transition-time"] = Theme.animationNormal
            data["control-center-margin-top"] = (previewMode ? 52 : Preferences.barMargin) + Theme.barHeight
                    + 10
            data["control-center-margin-right"] = Preferences.barMargin
            data["control-center-margin-left"] = Preferences.barMargin
            data["control-center-margin-bottom"] = 12
            data["text-empty"] = "No notifications yet"
            var widgets = data["widget-config"] || {}
            widgets.title = Object.assign({}, widgets.title || {}, {
                                              text: "Notifications",
                                              "button-text": "Clear all"
                                          })
            widgets.dnd = Object.assign({}, widgets.dnd || {}, {
                                            text: "Do Not Disturb"
                                        })
            data["widget-config"] = widgets
            var css = template.text().replace(/@ACCENT@/g, Preferences.accent).replace(/@BACKGROUND_RGB@/g,
                                                                                       [Theme.base.r,
                                                                                        Theme.base.g,
                                                                                        Theme.base.b].map(
                                                                                           function (value) {
                                                                                               return Math.round(
                                                                                                           value * 255)
                                                                                           }).join(", ")).replace(
                        /@SURFACE@/g, String(Theme.surface)).replace(/@HOVER@/g, String(
                                                                         Theme.surfaceHover)).replace(
                        /@OPACITY@/g, String(Preferences.opacity)).replace(/@FONT@/g,
                                                                           Preferences.fontFamily).replace(
                        /@RADIUS@/g, String(Theme.radiusLarge)).replace(/@ANIMATION@/g, String(
                                                                            Theme.animationNormal)).replace(
                        /@POPUP_OFFSET@/g, String(previewMode ? Theme.barHeight + 18 : 8))
            if (css.length < 100)
                throw new Error("Notification CSS template is empty")
            var json = JSON.stringify(data, null, 2) + "\n"
            var writeStyle = style.text() !== css
            var writeConfig = config.text() !== json
            failed = false
            pendingWrites = (writeStyle ? 1 : 0) + (writeConfig ? 1 : 0)
            if (pendingWrites === 0) {
                status = "Notification appearance is up to date."
                return
            }
            status = "Saving notification appearance…"
            if (writeStyle)
                style.setText(css)
            if (writeConfig)
                config.setText(json)
        } catch (error) {
            failure("Unable to apply appearance: " + error)
        }
    }
    function failure(message) {
        failed = true
        status = message
        pendingWrites = 0
        console.error("SeqShell notifications:", message)
    }
    function saved() {
        if (failed || pendingWrites === 0)
            return
        pendingWrites--
        if (pendingWrites === 0)
            reloadConfig.running = true
    }
    Timer {
        id: retry
        interval: 350
        onTriggered: root.apply()
    }
    FileView {
        id: template
        path: Qt.resolvedUrl("../notifications/style.css").toString().replace(/^file:\/\//, "")
        blockLoading: true
    }
    FileView {
        id: style
        path: root.configDirectory + "/swaync/style.css"
        atomicWrites: true
        blockLoading: true
        onSaved: root.saved()
        onSaveFailed: function (error) {
            root.failure("Unable to save CSS: " + error)
        }
    }
    FileView {
        id: config
        path: root.configDirectory + "/swaync/config.json"
        blockLoading: true
        atomicWrites: true
        onSaved: root.saved()
        onSaveFailed: function (error) {
            root.failure("Unable to save configuration: " + error)
        }
    }
    Process {
        id: reloadConfig
        command: ["swaync-client", "--skip-wait", "--reload-config"]
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.warn("SeqShell SwayNC config:", text.trim())
        }
        onExited: function (code) {
            if (code === 0)
                reloadStyle.running = true
            else
                root.failure("SwayNC configuration reload failed (" + code + ")")
        }
    }
    Process {
        id: reloadStyle
        command: ["swaync-client", "--skip-wait", "--reload-css"]
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.warn("SeqShell SwayNC CSS:", text.trim())
        }
        onExited: function (code) {
            if (code === 0)
                root.status = "Notification appearance updated."
            else
                root.failure("SwayNC CSS reload failed (" + code + ")")
        }
    }
}
