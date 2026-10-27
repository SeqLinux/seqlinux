import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"

Rectangle {
    id: root
    color: "#0c120f"
    // Explicit adapters let the same view be exercised without a real login daemon.
    property var greeter: typeof sddm !== "undefined" ? sddm : null
    property var users: typeof userModel !== "undefined" ? userModel : null
    property var sessions: typeof sessionModel !== "undefined" ? sessionModel : null
    property var layoutBackend: typeof keyboard !== "undefined" ? keyboard : null
    property var themeConfig: typeof config !== "undefined" ? config : ({})
    property bool busy: false
    property bool manualUser: false
    property string errorMessage: ""
    property date now: new Date()
    readonly property bool wide: width >= 960
    readonly property string username: manualUser || account.count === 0 ? usernameField.text.trim() : account.currentText
    readonly property string layoutName: {
        if (!layoutBackend || !layoutBackend.layouts || !layoutBackend.layouts.length)
            return ""
        const layout = layoutBackend.layouts[layoutBackend.currentLayout]
        return layout ? layout.shortName.toUpperCase() : ""
    }

    function selectLastUser() {
        if (!users || !users.lastUser)
            return
        for (let index = 0; index < account.count; ++index) {
            if (account.textAt(index) === users.lastUser) {
                account.currentIndex = index
                break
            }
        }
    }
    function signIn() {
        if (busy || !username || sessionChoice.currentIndex < 0 || !greeter)
            return
        errorMessage = ""
        busy = true
        greeter.login(username, password.text, sessionChoice.currentIndex)
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Connections {
        target: root.greeter
        function onLoginFailed() {
            root.busy = false
            root.errorMessage = "Sign-in failed. Check your username and password."
            password.clear()
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { password.clear() }
    }

    Image {
        anchors.fill: parent
        source: root.themeConfig.background || ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; color: "#d90b100d" }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#50183223" }
            GradientStop { position: 0.65; color: "#a80b100d" }
            GradientStop { position: 1; color: "#ed0b100d" }
        }
    }

    Row {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: root.wide ? 42 : 24
        spacing: 12
        Image {
            width: 30; height: 30
            source: root.themeConfig.logo || ""
            fillMode: Image.PreserveAspectFit
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "SeqLinux"
            color: "#f0f7f2"
            font.family: "Noto Sans"
            font.pixelSize: 19
            font.weight: Font.DemiBold
        }
    }
    Column {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.wide ? 42 : 24
        spacing: 3
        Text {
            anchors.right: parent.right
            text: Qt.formatDateTime(root.now, "HH:mm")
            color: "#e3eee7"
            font.family: "Noto Sans"
            font.pixelSize: 26
            font.weight: Font.Medium
        }
        Text {
            text: Qt.formatDateTime(root.now, "dddd, d MMMM")
            color: "#a8b7ad"
            font.family: "Noto Sans"
            font.pixelSize: 12
        }
    }

    Column {
        visible: root.wide
        x: Math.max(48, root.width * 0.08)
        width: Math.max(280, root.width * 0.40)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16
        Image {
            width: 96; height: 96
            source: root.themeConfig.logo || ""
            fillMode: Image.PreserveAspectFit
        }
        Text {
            text: "Make yourself\nat home."
            color: "#edf6ef"
            font.family: "Noto Sans"
            font.pixelSize: Math.min(54, root.width * 0.04)
            font.weight: Font.DemiBold
            lineHeight: 1.12
        }
        Rectangle { width: 46; height: 3; radius: 1.5; color: "#7dd69c" }
        Text {
            text: "Simple. Powerful. Yours."
            color: "#a8bbae"
            font.family: "Noto Sans"
            font.pixelSize: 16
        }
    }

    Rectangle {
        id: card
        objectName: "loginCard"
        width: Math.min(400, root.width - 40)
        height: form.implicitHeight + 56
        x: root.wide ? Math.min(root.width - width - 48, root.width * 0.60) : (root.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        radius: 24
        color: "#ed151e18"
        border.color: "#3b5041"
        border.width: 1

        ColumnLayout {
            id: form
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 10
            Text {
                text: "Welcome back"
                color: "#f0f7f2"
                font.family: "Noto Sans"
                font.pixelSize: 26
                font.weight: Font.DemiBold
            }
            Text {
                Layout.bottomMargin: 12
                text: "Sign in to your desktop."
                color: "#a3b5a9"
                font.family: "Noto Sans"
                font.pixelSize: 13
            }
            Label { text: "Account"; color: "#b8c9bd"; font.pixelSize: 12 }
            SeqCombo {
                id: account
                objectName: "account"
                Layout.fillWidth: true
                visible: !root.manualUser && count > 0
                enabled: !root.busy
                model: root.users
                textRole: "name"
                onCountChanged: root.selectLastUser()
                Accessible.name: "Account"
            }
            SeqField {
                id: usernameField
                objectName: "username"
                Layout.fillWidth: true
                visible: root.manualUser || account.count === 0
                enabled: !root.busy
                placeholderText: "Username"
                Accessible.name: "Username"
                onAccepted: password.forceActiveFocus()
            }
            SeqButton {
                objectName: "otherAccount"
                Layout.alignment: Qt.AlignRight
                implicitHeight: 28
                quiet: true
                text: root.manualUser ? "Choose an account" : "Other account"
                enabled: !root.busy && account.count > 0
                onClicked: {
                    root.manualUser = !root.manualUser
                    if (root.manualUser)
                        usernameField.forceActiveFocus()
                }
            }
            Label { text: "Password"; color: "#b8c9bd"; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                SeqField {
                    id: password
                    objectName: "password"
                    Layout.fillWidth: true
                    echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
                    passwordMaskDelay: 0
                    placeholderText: "Password"
                    enabled: !root.busy
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    Accessible.name: "Password"
                    onAccepted: root.signIn()
                }
                SeqButton {
                    id: showPassword
                    checkable: true
                    text: checked ? "Hide" : "Show"
                    enabled: !root.busy
                    Accessible.name: "Show password"
                }
            }
            Label {
                visible: !!root.layoutBackend && root.layoutBackend.capsLock
                text: "Caps Lock is on"
                color: "#e9c879"
                font.pixelSize: 12
            }
            Label { Layout.topMargin: 6; text: "Desktop session"; color: "#b8c9bd"; font.pixelSize: 12 }
            SeqCombo {
                id: sessionChoice
                objectName: "session"
                Layout.fillWidth: true
                enabled: !root.busy
                model: root.sessions
                textRole: "name"
                currentIndex: root.sessions ? Math.max(0, root.sessions.lastIndex) : -1
                Accessible.name: "Desktop session"
            }
            Label {
                objectName: "loginError"
                Layout.fillWidth: true
                Layout.topMargin: 3
                visible: text !== ""
                text: root.errorMessage
                color: "#f2a29a"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
            SeqButton {
                objectName: "signIn"
                Layout.fillWidth: true
                Layout.topMargin: 10
                primary: true
                text: root.busy ? "Signing in…" : "Sign in"
                enabled: !!root.username && sessionChoice.count > 0 && !root.busy
                onClicked: root.signIn()
            }
        }
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 8
        Text {
            text: root.themeConfig.releaseLabel || "SeqLinux"
            color: "#81978a"
            font.family: "Noto Sans"
            font.pixelSize: 12
        }
        Item { Layout.fillWidth: true }
        SeqButton {
            visible: root.layoutName !== ""
            text: root.layoutName
            quiet: true
            implicitHeight: 36
            onClicked: root.layoutBackend.currentLayout = (root.layoutBackend.currentLayout + 1) % root.layoutBackend.layouts.length
        }
        SeqButton {
            text: "Suspend"
            quiet: true
            implicitHeight: 36
            visible: !!root.greeter && root.greeter.canSuspend
            enabled: !root.busy
            onClicked: root.greeter.suspend()
        }
        SeqButton {
            text: "Restart"
            quiet: true
            implicitHeight: 36
            enabled: !root.busy
            onClicked: root.greeter.reboot()
        }
        SeqButton {
            text: "Shut down"
            implicitHeight: 36
            enabled: !root.busy
            onClicked: root.greeter.powerOff()
        }
    }
    Component.onCompleted: {
        selectLastUser()
        password.forceActiveFocus()
    }
}
