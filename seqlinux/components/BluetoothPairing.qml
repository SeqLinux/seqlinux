import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"

PanelWindow {
    id: root
    required property var service
    property var targetScreen: null
    readonly property var prompt: service.prompt
    readonly property bool inputRequired: prompt && ["pin", "passkey"].indexOf(prompt.kind) >= 0
    readonly property bool displayOnly: prompt && prompt.kind.indexOf("display_") === 0
    screen: targetScreen || Quickshell.screens[0]
    visible: !!prompt
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "seqshell-bluetooth-pairing"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    function reject() {
        service.request("cancel", {})
        code.clear()
    }
    function submit() {
        if (prompt && !displayOnly) {
            service.request("reply", {
                                id: prompt.id,
                                accept: true,
                                value: code.text
                            })
            code.clear()
        }
    }
    onPromptChanged: {
        code.clear()
        if (prompt)
            Qt.callLater(function () {
                if (root.inputRequired)
                    code.forceActiveFocus()
                else
                    keyboard.forceActiveFocus()
            })
    }
    Item {
        id: keyboard
        Keys.onEscapePressed: root.reject()
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.overlay
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, root.width - 32)
        height: content.implicitHeight + 40
        color: Theme.panel
        radius: Theme.radiusLarge
        border.width: 1
        border.color: Theme.border
        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14
            Text {
                text: "Bluetooth pairing"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 20
            }
            Text {
                Layout.fillWidth: true
                text: root.prompt ? root.prompt.name : ""
                color: Theme.accent
                font.pixelSize: 14
                wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                text: !root.prompt ? "" : root.displayOnly
                                     ? "Enter this code on the other device, then press Enter there." :
                                       root.inputRequired ? "Enter the PIN or passkey shown on the device." :
                                                            root.prompt.kind === "confirm"
                                                            ? "Confirm that both devices show the same code." :
                                                              "Allow this device to pair or use the requested Bluetooth service?"
                color: Theme.textMuted
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Text {
                visible: root.prompt && !!root.prompt.code
                text: root.prompt ? root.prompt.code || "" : ""
                color: Theme.text
                font.pixelSize: 32
                font.letterSpacing: 6
                Layout.alignment: Qt.AlignHCenter
            }
            InputField {
                id: code
                Layout.fillWidth: true
                visible: root.inputRequired
                placeholderText: root.prompt && root.prompt.kind === "passkey" ? "Six-digit passkey" : "PIN"
                maximumLength: 16
                onAccepted: root.submit()
                Keys.onEscapePressed: root.reject()
            }
            RowLayout {
                ActionButton {
                    text: "Cancel"
                    onClicked: root.reject()
                }
                ActionButton {
                    visible: !root.displayOnly
                    text: root.inputRequired ? "Submit" : "Confirm"
                    enabled: !root.inputRequired || code.text.length > 0
                    onClicked: root.submit()
                }
            }
            Text {
                Layout.fillWidth: true
                visible: root.service.failed
                text: root.service.failed ? root.service.status : ""
                color: Theme.critical
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
