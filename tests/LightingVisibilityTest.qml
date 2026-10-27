// UI safety checks with injected state; never read or change real lighting.
import QtQuick
import Quickshell
// Stage this file as shell.qml beside a copy of seqlinux/ for Quickshell's VFS.
import "seqlinux/settings"

ShellRoot {
    QtObject {
        id: feature
        property var data: ({
                                isThinkPad: false,
                                devices: [
                                    {
                                        id: "fake",
                                        maximum: 2
                                    }
                                ]
                            })
        property bool busy: false
        function refresh() {
        }
        function perform() {
            throw new Error("No writes allowed in UI tests")
        }
    }
    QtObject {
        id: brightness
        property bool available: false
        property real value: 0
        function refresh() {
        }
        function setValue() {
            throw new Error("No writes allowed in UI tests")
        }
    }
    LightingSettings {
        id: page
        service: feature
        brightnessService: brightness
    }
    Timer {
        interval: 50
        running: true
        onTriggered: {
            if (page.thinkPad || page.lightingDevices.length)
                throw new Error("Non-ThinkPad must hide ThinkPad controls")
            feature.data = {
                isThinkPad: true,
                devices: []
            }
            if (!page.thinkPad || page.lightingDevices.length)
                throw new Error("ThinkPad without devices must not create controls")
            console.log("PASS: ThinkPad lighting visibility")
            Qt.quit()
        }
    }
}
