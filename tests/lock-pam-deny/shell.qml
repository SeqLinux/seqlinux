// Exercise native PAM failure without attempting the real user's password.
import QtQuick
import Quickshell
import Quickshell.Services.Pam

ShellRoot {
    PamContext {
        id: authentication
        config: "deny"
        configDirectory: "pam"
        onCompleted: function (result) {
            if (result === PamResult.Success)
                throw new Error("Deny policy must never authenticate")
            console.log("PASS: PAM denied authentication without unlocking")
            Qt.quit()
        }
    }
    Component.onCompleted: authentication.start()
    Timer {
        interval: 5000
        running: true
        onTriggered: {
            throw new Error("PAM failure test timed out")
        }
    }
}
