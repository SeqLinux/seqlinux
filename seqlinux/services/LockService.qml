import QtQuick
import Quickshell
import Quickshell.Io

// The panel only starts the independent locker; it never handles credentials.
Scope {
    id: root
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/seq-lock"
    function start(preview) {
        if (command.running)
            return
        command.command = preview ? [helper, "preview"] : [helper]
        command.running = true
    }
    Process {
        id: command
        stdout: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.info("Seq Lock:", text.trim())
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.error("Seq Lock:", text.trim())
        }
        onExited: function (code) {
            if (code !== 0)
                console.error("Seq Lock helper exited:", code)
        }
    }
}
