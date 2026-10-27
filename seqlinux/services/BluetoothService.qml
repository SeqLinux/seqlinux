import QtQuick
import Quickshell
import Quickshell.Io

// One event-driven BlueZ connection also owns our application-specific pairing agent.
Scope {
    id: root
    property var adapters: []
    property var devices: []
    property var operations: []
    property var prompt: null
    property bool ready: false
    property bool agentReady: false
    property bool available: false
    property bool failed: false
    property string status: "Starting Bluetooth…"
    property string adapterPath: ""
    readonly property var adapter: adapters.find(function (item) {
        return item.path === root.adapterPath
    }) || adapters[0] || null
    readonly property var visibleDevices: devices.filter(function (item) {
        return root.adapter && item.adapter === root.adapter.path
    }).sort(function (a, b) {
        return Number(b.connected) - Number(a.connected) || Number(b.paired) - Number(a.paired) || a.name.localeCompare(
                    b.name)
    })
    function request(action, payload) {
        if (!bridge.running || !ready)
            return false
        status = ""
        failed = false
        bridge.write(JSON.stringify(Object.assign({
                                                      action: action
                                                  }, payload || {})) + "\n")
        return true
    }
    function busy(path) {
        return operations.some(function (item) {
            return item.path === path
        })
    }
    function pairing(path) {
        return operations.some(function (item) {
            return item.path === path && item.action === "pair"
        })
    }
    function stopScanning() {
        request("stop_all_scans", {})
    }
    function chooseAdapter(path) {
        stopScanning()
        adapterPath = path
    }
    function restart() {
        if (!bridge.running) {
            status = "Starting Bluetooth…"
            bridge.running = true
        }
    }
    Process {
        id: bridge
        command: ["python3", "-B", decodeURIComponent(Qt.resolvedUrl(
                                                          "../backend/bluetooth_bridge.py").toString().replace(
                                                          /^file:\/\//, ""))]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: function (data) {
                try {
                    const reply = JSON.parse(data)
                    if (reply.event === "state") {
                        root.ready = true
                        root.available = reply.available
                        root.agentReady = reply.agentReady
                        root.adapters = reply.adapters
                        root.devices = reply.devices
                        root.operations = reply.busy
                        if (root.status === "Starting Bluetooth…")
                            root.status = ""
                    } else if (reply.event === "prompt")
                        root.prompt = reply.prompt
                    else if (reply.event === "result") {
                        root.status = reply.message
                        root.failed = !reply.ok
                    }
                } catch (error) {
                    root.status = "Invalid Bluetooth backend response"
                    root.failed = true
                    console.error(root.status, error)
                }
            }
        }
        stderr: SplitParser {
            onRead: function (data) {
                if (data.trim())
                    console.error(data.trim())
            }
        }
        onExited: function (code) {
            root.ready = false
            root.available = false
            root.agentReady = false
            root.prompt = null
            root.operations = []
            root.status = "Bluetooth backend stopped (" + code + "). Retry below."
            root.failed = true
        }
    }
}
