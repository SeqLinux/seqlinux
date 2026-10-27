import QtQuick
import Quickshell
import Quickshell.Services.Pam

// One PAM conversation for all lock surfaces. Credentials never leave PamContext.
Scope {
    id: root
    signal authenticated
    signal clearInputs
    readonly property bool ready: pam.active && pam.responseRequired
    readonly property bool responseVisible: pam.responseVisible
    readonly property bool canRetry: !pam.active && failed
    property string status: "Preparing secure session lock…"
    property bool failed: false

    function begin() {
        if (pam.active)
            return
        clearInputs()
        failed = false
        status = "Waiting for system authentication…"
        if (!pam.start()) {
            failed = true
            status = "Authentication could not start. Retry below."
            console.error("Seq Lock: PAM could not start")
        }
    }
    function submit(response) {
        if (ready)
            pam.respond(response)
    }
    PamContext {
        id: pam
        // System-owned login policy, matching the previous Hyprlock include chain.
        // Keep user unset: PAM authenticates the current UID, not an environment name.
        config: "login"
        onPamMessage: {
            root.status = message || "Enter your password"
            root.failed = messageIsError
        }
        onError: function (error) {
            console.error("Seq Lock PAM:", PamError.toString(error))
        }
        onCompleted: function (result) {
            root.clearInputs()
            if (result === PamResult.Success) {
                console.info("Seq Lock: system authentication succeeded")
                root.authenticated()
            } else {
                root.failed = true
                root.status = result === PamResult.Error ? "Authentication error. Retry below." :
                                                           "Authentication failed. Please try again."
                // Never turn a failure, abort or timeout into an unlock.
                if (result === PamResult.Failed)
                    retryDelay.restart()
            }
        }
    }
    Timer {
        id: retryDelay
        interval: 1500
        onTriggered: root.begin()
    }
}
