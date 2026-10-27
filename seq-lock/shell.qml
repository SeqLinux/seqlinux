pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "components"
import "services"

ShellRoot {
    id: root
    readonly property bool preview: Quickshell.env("SEQSHELL_LOCK_PREVIEW") === "1"
    property bool unlockApproved: false
    Component.onCompleted: Quickshell.watchFiles = false
    LockInformation {
        id: informationBackend
    }
    Authentication {
        id: authBackend
        onAuthenticated: {
            if (sessionLock.secure && !root.preview) {
                root.unlockApproved = true
                sessionLock.locked = false
                exitDelay.start()
            }
        }
    }
    WlSessionLock {
        id: sessionLock
        locked: !root.preview
        onSecureChanged: {
            if (secure) {
                console.info("Seq Lock: compositor confirmed secure coverage")
                authBackend.begin()
            }
        }
        WlSessionLockSurface {
            id: surface
            color: "#121613"
            LockView {
                anchors.fill: parent
                authentication: authBackend
                information: informationBackend
                outputName: surface.screen ? surface.screen.name : ""
            }
        }
    }
    Timer {
        id: exitDelay
        interval: 200
        onTriggered: if (root.unlockApproved && !sessionLock.secure)
                         Qt.quit()
    }
    // Preview does not create any lock surface or run PAM authentication.
    Variants {
        model: root.preview ? Quickshell.screens : []
        PanelWindow {
            id: previewWindow
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "#121613"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "seq-lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            LockView {
                anchors.fill: parent
                preview: true
                authentication: authBackend
                information: informationBackend
                outputName: previewWindow.screen ? previewWindow.screen.name : ""
                onClosePreview: Qt.quit()
            }
        }
    }
    IpcHandler {
        target: "lock"
        function status(): string {
            return JSON.stringify({
                                      preview: root.preview,
                                      secure: sessionLock.secure,
                                      locked: sessionLock.locked
                                  })
        }
        function closePreview(): bool {
            if (!root.preview)
                return false
            Qt.quit()
            return true
        }
        // Deliberately no unlock/authentication/credential IPC endpoint.
    }
}
