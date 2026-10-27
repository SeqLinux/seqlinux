// A simulated prompt: no BlueZ connection or real device operation is created.
import QtQuick
import Quickshell
import "seqlinux/components"

ShellRoot {
    QtObject {
        id: backend
        property var prompt: ({
                                  id: "test",
                                  kind: "confirm",
                                  name: "Preview · test device",
                                  code: "123456"
                              })
        property bool failed: false
        property string status: ""
        property bool confirmed: false
        function request(action, payload) {
            if (action !== "reply" || payload.accept !== true || payload.id !== "test")
                throw new Error("Unexpected pairing response")
            confirmed = true
            prompt = null
            return true
        }
    }
    BluetoothPairing {
        id: dialog
        service: backend
    }
    Timer {
        interval: 700
        running: true
        onTriggered: {
            if (!dialog.visible)
                throw new Error("Confirmation prompt must be visible")
            dialog.submit()
            if (!backend.confirmed || dialog.visible)
                throw new Error("Prompt must close after acceptance")
            console.log("PASS: custom Bluetooth confirmation UI")
            Qt.quit()
        }
    }
}
