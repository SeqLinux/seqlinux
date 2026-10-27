import QtQml

// Deliberately self-contained: no Process, D-Bus, filesystem, network or reboot API.
QtObject {
    id: root
    readonly property bool preview: true
    readonly property var hardware: ({})
    property bool running: false
    property real progress: 0
    signal finished
    readonly property int stage: Math.min(4, Math.floor(progress / 20))
    function start() {
        if (running)
            return false
        progress = 0
        running = true
        ticker.start()
        return true
    }
    function reset() {
        if (running)
            return false
        progress = 0
        return true
    }
    property Timer ticker: Timer {
        interval: 160
        repeat: true
        onTriggered: {
            root.progress = Math.min(100, root.progress + 2)
            if (root.progress === 100) {
                stop()
                root.running = false
                root.finished()
            }
        }
    }
}
