import QtQuick
import Quickshell
import Quickshell.Io

// Observe command replies: hyprctl can return an error message with exit code zero.
Scope {
    id: root
    readonly property bool busy: process.running
    property string error: ""
    property string action: ""
    signal succeeded

    function run(requestedAction) {
        if (busy)
            return
        const commands = {
            logout: ["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"],
            suspend: ["systemctl", "suspend"],
            reboot: ["systemctl", "reboot"],
            shutdown: ["systemctl", "poweroff"]
        }
        if (!commands[requestedAction]) {
            error = "Unsupported session action"
            return
        }
        action = requestedAction
        error = ""
        process.command = commands[action]
        process.running = true
    }

    Process {
        id: process
        stdout: StdioCollector {
            id: output
        }
        stderr: StdioCollector {
            id: diagnostic
        }
        onExited: function (code) {
            if (code !== 0 || (root.action === "logout" && output.text.trim() !== "ok")) {
                root.error = (diagnostic.text.trim() || output.text.trim() || "Command failed (" + code
                              + ")").slice(0, 600)
                console.error("SeqShell session action:", root.action, root.error)
            } else {
                root.succeeded()
            }
        }
    }
}
