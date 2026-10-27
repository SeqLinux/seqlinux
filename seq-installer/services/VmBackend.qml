import QtQml

// Explicit native-host injection. The standalone preview never creates this bridge.
QtObject {
    id: root
    required property var bridge
    required property var controller
    required property var credentialSource
    readonly property bool preview: false
    readonly property bool running: bridge.running
    readonly property bool ready: bridge.ready
    readonly property bool failed: bridge.failed
    readonly property var disks: bridge.disks
    readonly property var hardware: ("hardware" in bridge) ? bridge.hardware : ({})
    readonly property string message: bridge.message
    readonly property real progress: bridge.completed ? 100 : 0
    readonly property int stage: bridge.stage
    signal finished
    function refresh() {
        if (!running) {
            controller.reviewConfirmed = false
            bridge.refresh()
        }
    }
    function shutdown() {
        bridge.shutdown()
    }
    function restart() {
        bridge.restart()
    }
    function start() {
        if (!ready || running)
            return false
        const choices = controller.exportChoices()
        return bridge.start(choices, credentialSource.takePassword())
    }
    function reset() {
        if (running)
            return false
        bridge.refresh()
        return true
    }
    property Connections events: Connections {
        target: root.bridge
        function onFinished() {
            root.finished()
        }
    }
}
