// Own only the plain left-Super tap; never change window/workspace combinations.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../config"

Scope {
    id: root
    property string status: ""
    readonly property bool preview: Quickshell.env("SEQSHELL_PREVIEW") === "1"
    function apply() {
        if (preview || update.running)
            return
        var code = 'hl.unbind("SUPER + SUPER_L")'
        if (Preferences.superTapAction !== "none")
            code += '; hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("qs -c seqlinux ipc call super tap"), {release=true})'
        update.command = ["hyprctl", "eval", code]
        update.running = true
    }
    Connections {
        target: Preferences
        function onSuperTapActionChanged() {
            delay.restart()
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                delay.restart()
        }
    }
    Timer {
        id: delay
        interval: 250
        running: !root.preview
        onTriggered: root.apply()
    }
    Process {
        id: update
        stdout: StdioCollector {
            onStreamFinished: {
                root.status = text.trim() === "ok" ? "" : text.trim()
                if (root.status)
                    console.error("Super key:", root.status)
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.error("Super key:", text.trim())
        }
        onExited: function (code) {
            if (code !== 0)
                root.status = "Super binding update failed"
        }
    }
}
