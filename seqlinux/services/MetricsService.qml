// Optional CPU/RAM metrics from procfs; do not poll when modules are disabled.
import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Scope {
    id: root
    property int cpuPercent: 0
    property int memoryPercent: 0
    property real lastTotal: 0
    property real lastIdle: 0
    function parseCpu(text) {
        var data = text.split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number)
        var total = data.reduce(function (a, b) {
            return a + b
        }, 0)
        var idle = data[3] + data[4]
        if (lastTotal > 0 && total > lastTotal)
            cpuPercent = Math.round(100 * (1 - (idle - lastIdle) / (total - lastTotal)))
        lastTotal = total
        lastIdle = idle
    }
    function parseMemory(text) {
        var total = text.match(/MemTotal:\s+(\d+)/), available = text.match(/MemAvailable:\s+(\d+)/)
        if (total && available)
            memoryPercent = Math.round(100 * (1 - Number(available[1]) / Number(total[1])))
    }
    FileView {
        id: cpu
        path: "/proc/stat"
        onLoaded: root.parseCpu(cpu.text())
    }
    FileView {
        id: memory
        path: "/proc/meminfo"
        onLoaded: root.parseMemory(memory.text())
    }
    Timer {
        interval: 3000
        repeat: true
        running: Preferences.showCpu || Preferences.showMemory
        triggeredOnStart: true
        onTriggered: {
            if (Preferences.showCpu)
                cpu.reload()
            if (Preferences.showMemory)
                memory.reload()
        }
    }
}
