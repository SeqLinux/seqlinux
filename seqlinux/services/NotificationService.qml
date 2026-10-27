// Subscribe to notification state without implementing a second competing notification server.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property int count: 0
    property bool dnd: false
    property bool available: subscriber.running

    function handleUpdate(line) {
        try {
            var data = JSON.parse(line)
            root.count = parseInt(data.text) || 0
            root.dnd = String(data.class).indexOf("dnd") >= 0
        } catch (error) {
            console.warn("SeqShell notifications: invalid SwayNC event:", error)
        }
    }

    function openCenter() {
        Quickshell.execDetached(["swaync-client", "--open-panel"])
    }

    function clearAll() {
        Quickshell.execDetached(["swaync-client", "--close-all"])
    }

    Process {
        id: subscriber
        command: ["swaync-client", "--subscribe-waybar"]
        running: true
        stdout: SplitParser {
            onRead: function (line) {
                root.handleUpdate(line)
            }
        }
        onExited: restartTimer.restart()
    }

    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: subscriber.running = true
    }
}
