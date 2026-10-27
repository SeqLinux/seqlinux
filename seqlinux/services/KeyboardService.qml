// Discover installed layouts and apply explicit choices through Hyprland's Lua API.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../config"

Scope {
    id: root
    property var layouts: []
    property string activeCode: ""
    property string activeName: ""
    property string keyboardName: ""
    property string currentLayouts: ""
    property string currentOptions: ""
    property string status: "Select one to four keyboard languages and click Apply."
    property bool busy: applyProcess.running
    property string pendingLayouts: ""
    property string pendingOptions: ""
    property bool applyAccepted: false

    function loadLayouts() {
        var lines = rules.text().split("\n"), inLayouts = false, result = []
        for (var i = 0; i < lines.length; ++i) {
            if (lines[i].indexOf("! layout") === 0) {
                inLayouts = true
                continue
            }
            if (inLayouts && lines[i].indexOf("!") === 0)
                break
            if (!inLayouts)
                continue
            var match = lines[i].match(/^\s+(\S+)\s+(.+)$/)
            if (match)
                result.push({
                                code: match[1],
                                name: match[2]
                            })
        }
        layouts = result
    }
    function refresh() {
        if (!query.running)
            query.running = true
    }
    function apply(layoutString, option) {
        var selected = layoutString.split(",")
        var options = ["", "grp:win_space_toggle", "grp:alt_shift_toggle", "grp:ctrl_shift_toggle",
                       "grp:caps_toggle"]
        if (busy || selected.length < 1 || selected.length > 4 || options.indexOf(option) < 0)
            return
        for (var i = 0; i < selected.length; ++i) {
            if (!layouts.some(function (item) {
                return item.code === selected[i]
            })) {
                status = "Unknown keyboard layout"
                return
            }
        }
        pendingLayouts = layoutString
        pendingOptions = option
        applyAccepted = false
        // Codes come from the installed XKB catalogue, options from the allowlist.
        applyProcess.command = ["hyprctl", "eval", "hl.config({input={kb_layout=" + JSON.stringify(
                                    layoutString) + ",kb_options=" + JSON.stringify(option) + "}})"]
        status = "Applying keyboard layouts…"
        applyProcess.running = true
    }
    function next() {
        if (switchProcess.running)
            return
        switchProcess.command = ["hyprctl", "switchxkblayout", keyboardName || "all", "next"]
        switchProcess.running = true
    }
    FileView {
        id: rules
        path: "/usr/share/X11/xkb/rules/evdev.lst"
        blockLoading: true
    }
    Process {
        id: query
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(text)
                    var keyboards = data.keyboards || []
                    // ThinkPad hotkey/video devices also appear as keyboards and
                    // can be marked main without following the physical layout.
                    var physical = keyboards.filter(function (item) {
                        return !/(video-bus|power-button|sleep-button|extra-buttons)/.test(item.name)
                    })
                    var keyboard = physical.find(function (item) {
                        return item.main
                    }) || physical[0] || keyboards.find(function (item) {
                        return item.main
                    }) || keyboards[0]
                    if (!keyboard)
                        return
                    root.keyboardName = keyboard.name
                    root.activeName = keyboard.active_keymap || "Keyboard"
                    root.currentLayouts = keyboard.layout || "us"
                    root.currentOptions = keyboard.options || ""
                    root.activeCode = root.currentLayouts.split(",")[keyboard.active_layout_index || 0]
                            || "us"

                    if (Preferences.keyboardManaged && !root.busy && !Quickshell.env(
                                "SEQSHELL_SETTINGS_PATH") && (root.currentLayouts
                                                              !== Preferences.keyboardLayouts
                                                              || root.currentOptions
                                                              !== Preferences.keyboardOptions))
                        restoreDelay.restart()
                } catch (error) {
                    console.warn("SeqShell keyboard:", error)
                }
            }
        }
    }
    Process {
        id: applyProcess
        stdout: StdioCollector {
            onStreamFinished: {
                root.applyAccepted = text.trim() === "ok"
                if (!root.applyAccepted) {
                    root.status = text.trim()
                    console.error("SeqShell keyboard:", text.trim())
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                                  root.status = text.trim()
                                  console.error("SeqShell keyboard:", text.trim())
                              }
        }
        onExited: function (code) {
            if (code === 0 && root.applyAccepted) {
                Preferences.keyboardLayouts = root.pendingLayouts
                Preferences.keyboardOptions = root.pendingOptions
                Preferences.keyboardManaged = true
                Preferences.sync()
                root.status = "Keyboard languages applied and saved."
                root.refresh()
            } else
                root.status = "Could not apply keyboard layouts (" + code + ")"
        }
    }
    Process {
        id: switchProcess
        command: ["hyprctl", "switchxkblayout", "all", "next"]
        onExited: function (code) {
            if (code !== 0)
                console.warn("SeqShell keyboard switch failed:", code)
            root.refresh()
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout")
                refreshDelay.restart()
            if (event.name === "configreloaded" && Preferences.keyboardManaged)
                refreshDelay.restart()
        }
    }
    Timer {
        id: refreshDelay
        interval: 80
        onTriggered: root.refresh()
    }
    Timer {
        id: restoreDelay
        interval: 400
        onTriggered: root.apply(Preferences.keyboardLayouts, Preferences.keyboardOptions)
    }
    Component.onCompleted: {
        loadLayouts()
        refresh()
        if (Preferences.keyboardManaged && !Quickshell.env("SEQSHELL_SETTINGS_PATH"))
            restoreDelay.start()
    }
}
