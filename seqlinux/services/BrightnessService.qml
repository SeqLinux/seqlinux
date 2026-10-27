// Read brightness on demand and apply explicit edits through brightnessctl.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    signal osdRequested(real value)

    property bool available: false
    property real value: 0
    property string deviceName: ""

    function refresh() {
        if (!query.running)
            query.running = true
    }

    function setValue(newValue) {
        if (!available)
            return
        value = Math.max(0.05, Math.min(1, newValue))
        osdRequested(value)
        apply.command = ["brightnessctl", "set", Math.round(value * 100) + "%"]
        apply.running = false
        apply.running = true
    }

    function adjust(delta) {
        setValue(value + delta)
    }

    Process {
        id: query
        command: ["brightnessctl", "-m"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.trim().split(",")
                root.available = parts.length >= 4
                if (root.available) {
                    root.deviceName = parts[0]
                    root.value = Math.max(0, Math.min(1, parseInt(parts[3]) / 100))
                }
            }
        }
    }

    Process {
        id: apply
        onExited: root.refresh()
    }
}
