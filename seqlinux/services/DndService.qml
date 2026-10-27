// SwayNC compatibility backend for Do Not Disturb during the shell migration.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool enabled: false
    property bool available: false

    function refresh() {
        if (!query.running)
            query.running = true
    }

    function toggle() {
        toggleProcess.running = false
        toggleProcess.running = true
    }

    Process {
        id: query
        command: ["swaync-client", "--skip-wait", "--get-dnd"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var state = text.trim().toLowerCase()
                root.available = state === "true" || state === "false"
                root.enabled = state === "true"
            }
        }
    }

    Process {
        id: toggleProcess
        command: ["swaync-client", "--skip-wait", "--toggle-dnd"]
        stdout: StdioCollector {
            onStreamFinished: {
                var state = text.trim().toLowerCase()
                root.available = state === "true" || state === "false"
                root.enabled = state === "true"
            }
        }
    }
}
