pragma ComponentBehavior: Bound
import QtQuick
import "services"

Main {
    id: root
    required property var nativeBridge
    installationBackend: vmBackend
    title: "SeqLinux Installer"
    VmBackend {
        id: vmBackend
        bridge: root.nativeBridge
        controller: root.controller
        credentialSource: root.credentialSource
    }
}
