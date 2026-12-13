import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../config"

Rectangle {
    id: root
    required property var authentication
    required property var information
    required property string outputName
    property bool preview: false
    property bool capsWarning: false
    readonly property bool blurWallpaper: LockPreferences.lockBlur && GraphicsInfo.api !== GraphicsInfo.Software
                                          && Quickshell.env("QT_QUICK_BACKEND") !== "software"
    signal closePreview
    color: LockPreferences.backgroundColor
    Image {
        id: wallpaper
        anchors.fill: parent
        readonly property url defaultWallpaper: "file:///usr/share/backgrounds/seqlinux/default.png"
        readonly property url requestedWallpaper: {
            if (LockPreferences.lockBackground === "custom")
                return LockPreferences.lockWallpaper || defaultWallpaper
            if (LockPreferences.lockBackground === "wallpaper")
                return root.information.wallpapers[root.outputName] || defaultWallpaper
            return ""
        }
        property url failedWallpaper: ""
        source: requestedWallpaper.toString() !== "" && requestedWallpaper === failedWallpaper
                ? defaultWallpaper : requestedWallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 1920
        visible: !root.blurWallpaper
        onRequestedWallpaperChanged: failedWallpaper = ""
        onStatusChanged: {
            if (status === Image.Error && source !== defaultWallpaper)
                failedWallpaper = requestedWallpaper
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        visible: root.blurWallpaper && wallpaper.status === Image.Ready
        blurEnabled: true
        blur: 0.8
        blurMax: 64
        autoPaddingEnabled: false
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Math.max(0.2, Math.min(0.95, LockPreferences.lockDim / 100))
    }
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(40, root.height * 0.17)
        spacing: 6
        Text {
            visible: LockPreferences.lockShowClock
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, LockPreferences.clock24h ? "HH:mm" : "hh:mm AP")
            color: "#f0f4f1"
            font.family: LockPreferences.fontFamily
            font.pixelSize: LockPreferences.lockClockSize
            font.weight: Font.Light
        }
        Text {
            visible: LockPreferences.lockShowDate
            Layout.alignment: Qt.AlignHCenter
            text: Qt.locale("en_US").toString(clock.date, "dddd, d MMMM")
            color: "#b7c4bc"
            font.family: LockPreferences.fontFamily
            font.pixelSize: 16
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(root.height - height - 35, root.height * 0.47)
        width: Math.min(420, root.width - 40)
        height: content.implicitHeight + 48
        radius: Math.max(8, LockPreferences.cornerRadius)
        color: "#f0131815"
        border.width: 1
        border.color: "#34483a"
        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Image {
                    source: "../assets/logo.svg"
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: 96
                }
                Text {
                    text: "Seq Desktop"
                    color: "#edf4ef"
                    font.family: LockPreferences.fontFamily
                    font.pixelSize: 20
                }
            }
            Text {
                visible: LockPreferences.lockShowUser
                Layout.alignment: Qt.AlignHCenter
                text: root.information.username
                color: LockPreferences.accent
                font.family: LockPreferences.fontFamily
                font.pixelSize: 14
            }
            TextField {
                id: response
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                enabled: !root.preview && root.authentication.ready
                echoMode: root.authentication.responseVisible ? TextInput.Normal : TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                placeholderText: root.preview ? "Password · disabled in preview" : "Password"
                color: "#edf4ef"
                placeholderTextColor: "#83968b"
                font.family: LockPreferences.fontFamily
                font.pixelSize: 15
                selectByMouse: false
                background: Rectangle {
                    color: "#202b24"
                    radius: 10
                    border.width: 1
                    border.color: response.activeFocus ? LockPreferences.accent : "#34483a"
                }
                onAccepted: {
                    root.authentication.submit(text)
                    clear()
                }
                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_CapsLock)
                        root.capsWarning = !root.capsWarning
                    // Esc clears input; it never unlocks or exits a real locker.
                    if (event.key === Qt.Key_Escape) {
                        clear()
                        event.accepted = true
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.preview ? "PREVIEW · YOUR SESSION IS NOT LOCKED" : root.authentication.status
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: root.authentication.failed ? "#f38686" : "#a9b9af"
                font.family: LockPreferences.fontFamily
                font.pixelSize: 12
            }
            Text {
                visible: root.capsWarning
                text: "Caps Lock may be on"
                color: "#e5bc78"
                Layout.alignment: Qt.AlignHCenter
            }
            Text {
                visible: LockPreferences.lockShowLayout && root.information.layout.length > 0
                text: "Keyboard · " + root.information.layout
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        response.clear()
                        root.information.nextLayout()
                    }
                }
                color: "#a9b9af"
                font.family: LockPreferences.fontFamily
                font.pixelSize: 11
                Layout.alignment: Qt.AlignHCenter
            }
            Button {
                id: unlockButton
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                text: root.preview ? "Close preview" : root.authentication.ready ? "Unlock" :
                                                                                   "Retry authentication"
                enabled: root.preview || root.authentication.ready || root.authentication.canRetry
                onClicked: {
                    if (root.preview)
                        root.closePreview()
                    else if (root.authentication.ready) {
                        root.authentication.submit(response.text)
                        response.clear()
                    } else
                        root.authentication.begin()
                }
                background: Rectangle {
                    radius: 10
                    color: LockPreferences.accent
                    opacity: unlockButton.enabled ? (unlockButton.down ? 0.7 : unlockButton.hovered ? 0.9 : 1) :
                                                    0.35
                }
                contentItem: Text {
                    text: unlockButton.text
                    color: "#102317"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font: unlockButton.font
                }
                font.family: LockPreferences.fontFamily
            }
        }
    }
    Connections {
        target: root.authentication
        function onClearInputs() {
            response.clear()
        }
        function onReadyChanged() {
            if (root.authentication.ready)
                response.forceActiveFocus()
        }
    }
    Keys.onEscapePressed: if (root.preview)
                              root.closePreview()
    Component.onCompleted: forceActiveFocus()
}
