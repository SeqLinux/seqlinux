// Desktop entry points and session actions; preserve the existing session switcher.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../config"
import "../components"

PanelWindow {
    id: menu

    property bool presented: false
    property bool windowVisible: false
    property bool confirming: false
    property string pendingAction: ""
    property string pendingTitle: ""
    property var targetScreen: null
    property bool previewMode: true
    // Keep session switching implemented, but hide this block from the current menu.
    property bool showDesktopSection: false

    signal launcherRequested(var requestedScreen)
    signal settingsRequested(var requestedScreen)
    signal lockRequested

    screen: targetScreen || Quickshell.screens[0]
    visible: windowVisible
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true
    color: "transparent"
    WlrLayershell.namespace: "seqshell-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: windowVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function show(requestedScreen) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        confirming = false
        windowVisible = true
        presented = true
        Qt.callLater(function () {
            keyboardSink.forceActiveFocus()
        })
    }

    function close() {
        if (!windowVisible)
            return
        presented = false
        closeTimer.restart()
    }

    function toggle(requestedScreen) {
        if (windowVisible && presented)
            close()
        else
            show(requestedScreen)
    }

    function requestConfirmation(action, title) {
        pendingAction = action
        pendingTitle = title
        confirming = true
    }

    function execute(action) {
        close()
        if (action === "lock")
            menu.lockRequested()
        else if (action === "logout")
            // This installation uses the Lua dispatcher, not legacy bare dispatcher names.
            Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch('exit')"])
        else if (action === "suspend")
            Quickshell.execDetached(["systemctl", "suspend"])
        else if (action === "reboot")
            Quickshell.execDetached(["systemctl", "reboot"])
        else if (action === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"])
        else if (action === "plasma") {
            switchSession.running = false
            switchSession.running = true
        }
    }

    Timer {
        id: closeTimer
        interval: Theme.animationNormal
        onTriggered: menu.windowVisible = false
    }

    Process {
        id: switchSession
        command: ["sudo", "-n", "/usr/local/bin/seq-set-session", "plasma"]
        onExited: function (exitCode) {
            if (exitCode === 0)
                Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch('exit')"])
            else
                Quickshell.execDetached(["notify-send", "SeqLinux", "Failed to select KDE Plasma"])
        }
    }

    Item {
        id: keyboardSink
        focus: true
        Keys.onEscapePressed: menu.close()
    }

    Rectangle {
        anchors.fill: parent
        color: "#46050706"
        opacity: menu.presented ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: menu.close()
        }
    }

    Rectangle {
        id: card
        anchors {
            top: parent.top
            left: parent.left
            topMargin: (menu.previewMode ? 52 : Preferences.barMargin) + Theme.barHeight + 10
            leftMargin: Preferences.barMargin
        }
        width: Math.max(300, Math.min(360, menu.width - 20))
        height: Math.max(220, Math.min(menu.confirming ? 250 : menu.showDesktopSection ? 574 : 380,
                                       menu.height - anchors.topMargin - 10))
        clip: true
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: menu.presented ? 1 : 0
        scale: menu.presented ? 1 : 0.96
        transformOrigin: Item.TopLeft

        Behavior on height {
            NumberAnimation {
                duration: Theme.animationNormal
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animationSlow
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: function (mouse) {
                mouse.accepted = true
            }
        }

        ColumnLayout {
            visible: !menu.confirming
            anchors.fill: parent
            anchors.margins: 12
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.bottomMargin: 7
                SeqLogo {
                    Layout.preferredWidth: 27
                    Layout.preferredHeight: 27
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "SeqLinux"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "Seq Desktop"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                    }
                }
            }

            MenuAction {
                Layout.fillWidth: true
                icon: "󰍉"
                title: "Applications"
                subtitle: "Search installed applications"
                onClicked: {
                    menu.close()
                    menu.launcherRequested(menu.targetScreen)
                }
            }
            MenuAction {
                Layout.fillWidth: true
                icon: "󰒓"
                title: "SeqShell Settings"
                subtitle: "Customize your desktop shell"
                onClicked: {
                    menu.close()
                    menu.settingsRequested(menu.targetScreen)
                }
            }
            Rectangle {
                visible: menu.showDesktopSection
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.topMargin: 6
                Layout.bottomMargin: 6
                color: Theme.border
            }
            Text {
                visible: menu.showDesktopSection
                Layout.leftMargin: 12
                text: "DESKTOP"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            MenuAction {
                visible: menu.showDesktopSection
                Layout.fillWidth: true
                icon: "󰣇"
                title: "Seq Desktop"
                subtitle: "Current session"
                active: true
            }
            MenuAction {
                visible: menu.showDesktopSection
                Layout.fillWidth: true
                icon: "󰖳"
                title: "KDE Plasma"
                subtitle: "Select for the next login and sign out"
                onClicked: menu.requestConfirmation("plasma", "Switch to KDE Plasma?")
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.topMargin: 6
                Layout.bottomMargin: 6
                color: Theme.border
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 4
                rowSpacing: 4
                MenuAction {
                    Layout.fillWidth: true
                    icon: "󰌾"
                    title: "Lock"
                    onClicked: menu.execute("lock")
                }
                MenuAction {
                    Layout.fillWidth: true
                    icon: "󰒲"
                    title: "Suspend"
                    onClicked: menu.execute("suspend")
                }
                MenuAction {
                    Layout.fillWidth: true
                    icon: "󰍃"
                    title: "Logout"
                    onClicked: menu.requestConfirmation("logout", "Log out of Seq Desktop?")
                }
                MenuAction {
                    Layout.fillWidth: true
                    icon: "󰜉"
                    title: "Reboot"
                    destructive: true
                    onClicked: menu.requestConfirmation("reboot", "Restart the computer?")
                }
                MenuAction {
                    Layout.fillWidth: true
                    icon: "󰐥"
                    title: "Shutdown"
                    destructive: true
                    onClicked: menu.requestConfirmation("shutdown", "Shut down the computer?")
                }
            }
        }

        ColumnLayout {
            visible: menu.confirming
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                radius: 16
                color: menu.pendingAction === "reboot" || menu.pendingAction === "shutdown" ? "#24ef7373" :
                                                                                              Theme.accentSoft
                Text {
                    anchors.centerIn: parent
                    text: "󰐥"
                    color: Theme.text
                    font.family: Theme.iconFont
                    font.pixelSize: 20
                }
            }
            Text {
                Layout.fillWidth: true
                text: menu.pendingTitle
                color: Theme.text
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.uiFont
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
            Item {
                Layout.fillHeight: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                MenuAction {
                    Layout.fillWidth: true
                    title: "Cancel"
                    onClicked: menu.confirming = false
                }
                MenuAction {
                    Layout.fillWidth: true
                    title: "Confirm"
                    destructive: menu.pendingAction === "reboot" || menu.pendingAction === "shutdown"
                    onClicked: menu.execute(menu.pendingAction)
                }
            }
        }
    }
}
