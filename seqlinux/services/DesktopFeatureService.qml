import QtQuick
import Quickshell
import Quickshell.Io

// On-demand JSON adapter. Backend modules validate all mutations and never poll here.
Scope {
    id: root
    required property string feature
    property var data: ({})
    property string status: ""
    property bool failed: false
    readonly property bool busy: command.running
    readonly property string helper: Qt.resolvedUrl("../backend/main.py").toString().replace(/^file:\/\//, "")

    function refresh() {
        perform("get", {})
    }

    function perform(action, payload) {
        if (busy)
            return false
        failed = false
        status = action === "get" ? "Loading…" : "Applying…"
        command.command = ["python3", helper, feature, action, JSON.stringify(payload || {})]
        command.running = true
        return true
    }

    Process {
        id: command
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text)
                    root.failed = !reply.ok
                    root.status = reply.message || ""
                    if (reply.ok)
                        root.data = reply.data
                } catch (error) {
                    root.failed = true
                    root.status = "Invalid SeqConf backend response: " + error
                    console.error(root.status)
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.error("SeqConf " + root.feature + ":", text.trim())
        }
        onExited: function (code) {
            if (code !== 0 && !root.failed) {
                root.failed = true
                root.status = "Backend exited with code " + code
            }
        }
    }
}
