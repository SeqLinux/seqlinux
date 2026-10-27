// Settings window composition; schema definitions and validation live outside the UI.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../config"
import "../components"

PanelWindow {
    id: root
    required property var notificationAppearance
    required property var notificationService
    required property var keyboardService
    required property var networkService
    required property var systemService
    required property var trayService
    required property var settingsController
    required property var desktopServices
    required property var brightnessService
    required property var bluetoothService
    property var targetScreen: null
    property string section: "appearance"
    property bool presented: false
    property bool resetConfirm: false
    property var authorizationService: null
    signal legacyPanelRequested
    signal lockRequested
    signal lockPreviewRequested
    signal displayIdentifyRequested
    readonly property var sections: SettingsSchema.sections
    readonly property var currentSection: sections.find(function (item) {
        return item.key === root.section
    }) || sections[0]
    readonly property var activeDesktopService: desktopServices.forSection(section)

    screen: targetScreen || Quickshell.screens[0]
    // Release the overlay for normal polkit dialogs, then return to this page.
    visible: presented && !(authorizationService && authorizationService.busy) && !bluetoothService.prompt
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "seqshell-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: if (visible)
                          Qt.callLater(function () {
                              keyboardSink.forceActiveFocus()
                          })

    Connections {
        target: root.authorizationService
        function onBusyChanged() {
            if (root.authorizationService && !root.authorizationService.busy) {
                root.authorizationService = null
                Qt.callLater(function () {
                    keyboardSink.forceActiveFocus()
                })
            }
        }
    }

    function show(requestedScreen, requestedSection) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        // Unknown/retired page links fall back to the default page.
        section = sections.some(function (item) {
            return item.key === requestedSection
        }) ? requestedSection : "appearance"
        resetConfirm = false
        settingsScroll.contentY = 0
        navigationScroll.contentY = 0
        presented = true
        Qt.callLater(function () {
            keyboardSink.forceActiveFocus()
        })
        navigationPosition.restart()
    }
    // Mapping a layer window schedules layout after callLater; wait for its size.
    Timer {
        id: navigationPosition
        interval: 60
        onTriggered: {
            var index = root.sections.findIndex(function (item) {
                return item.key === root.section
            })
            navigationScroll.contentY = Math.max(0, (index + 1) * 49 - navigationScroll.height)
        }
    }
    function close() {
        wallpaperPage.closeDialog()
        Preferences.sync()
        presented = false
    }
    function update(key, value) {
        return settingsController.update(key, value)
    }
    function chooseWallpaper() {
        wallpaperPage.chooseImage()
    }
    Item {
        id: keyboardSink
        focus: true
        Keys.onEscapePressed: root.close()
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.overlay
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(900, root.width - 32)
        height: Math.min(680, root.height - 48)
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        MouseArea {
            anchors.fill: parent
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 18
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    implicitWidth: 38
                    implicitHeight: 38
                    radius: 12
                    color: Theme.accentSoft
                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        font.family: Theme.iconFont
                        font.pixelSize: 20
                        color: Theme.accent
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "SeqShell"
                        font.family: Theme.uiFont
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: root.section === "displays"
                              ? "Arrange your desktop · Preview, then Keep to save" :
                                "Your desktop shell · changes save automatically"
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        color: Theme.textMuted
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
                HoverButton {
                    implicitWidth: 32
                    implicitHeight: 32
                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: Theme.textMuted
                        font.pixelSize: 24
                    }
                    onClicked: root.close()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.border
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 20
                ColumnLayout {
                    Layout.preferredWidth: root.width < 700 ? 145 : 180
                    Layout.minimumWidth: root.width < 700 ? 145 : 180
                    Layout.maximumWidth: root.width < 700 ? 145 : 180
                    Layout.fillHeight: true
                    spacing: 5
                    // The navigation scrolls independently as new sections are added.
                    Flickable {
                        id: navigationScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: navigation.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {}
                        ColumnLayout {
                            id: navigation
                            width: parent.width - 6
                            spacing: 5
                            Repeater {
                                model: root.sections
                                delegate: HoverButton {
                                    id: navigationItem
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    active: root.section === modelData.key
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: 12
                                        spacing: 10
                                        Text {
                                            text: navigationItem.modelData.icon
                                            font.family: Theme.iconFont
                                            font.pixelSize: 16
                                            color: Theme.accent
                                        }
                                        Text {
                                            text: navigationItem.modelData.title
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                            color: Theme.text
                                        }
                                    }
                                    onClicked: {
                                        root.section = modelData.key
                                        settingsScroll.contentY = 0
                                        root.resetConfirm = false
                                    }
                                }
                            }
                        }
                    }
                    HoverButton {
                        Layout.fillWidth: true
                        implicitHeight: 42
                        Text {
                            anchors.centerIn: parent
                            text: root.resetConfirm ? "Confirm reset" : "Reset settings"
                            color: root.resetConfirm ? Theme.critical : Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                        }
                        onClicked: {
                            if (root.resetConfirm) {
                                root.settingsController.reset()
                                root.resetConfirm = false
                            } else
                                root.resetConfirm = true
                        }
                    }
                }
                Flickable {
                    id: settingsScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 180
                    contentWidth: width
                    contentHeight: fields.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    ColumnLayout {
                        id: fields
                        width: settingsScroll.width - 10
                        spacing: 8
                        Text {
                            text: root.currentSection.title
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 18
                            Layout.bottomMargin: 8
                        }
                        LockSettings {
                            service: root.desktopServices.idle
                            visible: root.section === "lock"
                            Layout.fillWidth: true
                            onEdited: function (key, value) {
                                root.update(key, value)
                            }
                            onLockRequested: {
                                root.close()
                                root.lockRequested()
                            }
                            onPreviewRequested: {
                                root.close()
                                root.lockPreviewRequested()
                            }
                        }
                        Repeater {
                            model: root.currentSection.fields
                            delegate: SettingRow {
                                required property var modelData
                                field: modelData
                                Layout.fillWidth: true
                                onEdited: function (key, value) {
                                    root.update(key, value)
                                }
                            }
                        }
                        PanelEditor {
                            visible: root.section === "widgets"
                            Layout.fillWidth: true
                        }
                        RenderingSettings {
                            visible: root.section === "rendering"
                            Layout.fillWidth: true
                            service: root.desktopServices.rendering
                        }
                        AboutSettings {
                            visible: root.section === "about"
                            Layout.fillWidth: true
                            service: root.desktopServices.about
                            onExternalWindowRequested: root.close()
                        }
                        WallpaperSettings {
                            id: wallpaperPage
                            visible: root.section === "wallpapers"
                            Layout.fillWidth: true
                            service: root.desktopServices.wallpapers
                            displayService: root.desktopServices.displays
                        }
                        LightingSettings {
                            visible: root.section === "illumination"
                            Layout.fillWidth: true
                            service: root.desktopServices.illumination
                            brightnessService: root.brightnessService
                        }
                        DisplaySettings {
                            visible: root.section === "displays"
                            Layout.fillWidth: true
                            service: root.desktopServices.displays
                            onIdentifyRequested: root.displayIdentifyRequested()
                        }
                        BluetoothSettings {
                            visible: root.section === "bluetooth"
                            Layout.fillWidth: true
                            service: root.bluetoothService
                        }
                        ShortcutSettings {
                            visible: root.section === "shortcuts"
                            Layout.fillWidth: true
                            service: root.desktopServices.shortcuts
                        }
                        StorageSettings {
                            visible: root.section === "storage"
                            Layout.fillWidth: true
                            service: root.desktopServices.storage
                            onAuthorizationRequested: root.authorizationService = root.desktopServices.storage
                            onExternalWindowRequested: root.close()
                        }
                        UserSettings {
                            visible: root.section === "users"
                            Layout.fillWidth: true
                            service: root.desktopServices.users
                            onAuthorizationRequested: root.authorizationService = root.desktopServices.users
                            onExternalWindowRequested: root.close()
                        }
                        Text {
                            visible: !!root.activeDesktopService && text.length > 0
                            Layout.fillWidth: true
                            text: root.activeDesktopService ? root.activeDesktopService.status : ""
                            color: root.activeDesktopService && root.activeDesktopService.failed
                                   ? Theme.critical : Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                        TraySettings {
                            visible: root.section === "tray"
                            Layout.fillWidth: true
                            service: root.trayService
                        }
                        MenuAction {
                            visible: root.section === "panel"
                            Layout.fillWidth: true
                            title: "Restore Waybar for this session"
                            subtitle: "Recovery option · SeqShell remains the default at next login"
                            icon: "󰁯"
                            onClicked: {
                                root.close()
                                root.legacyPanelRequested()
                            }
                        }
                        KeyboardSettings {
                            visible: root.section === "keyboard"
                            Layout.fillWidth: true
                            service: root.keyboardService
                        }
                        SoundSettings {
                            visible: root.section === "sound"
                            Layout.fillWidth: true
                            service: root.systemService
                        }
                        NetworkSettings {
                            visible: root.section === "network"
                            Layout.fillWidth: true
                            service: root.networkService
                        }
                        NetworkProfileSettings {
                            visible: root.section === "profiles"
                            Layout.fillWidth: true
                            service: root.networkService.profileService
                        }
                        MenuAction {
                            visible: root.section === "notifications"
                            Layout.fillWidth: true
                            title: "Open notification history"
                            subtitle: "Dismiss, actions and Do Not Disturb"
                            icon: "󰂚"
                            onClicked: {
                                root.close()
                                root.notificationService.openCenter()
                            }
                        }
                        Text {
                            visible: root.section === "notifications"
                            Layout.fillWidth: true
                            text: root.notificationAppearance.status
                            color: root.notificationAppearance.failed ? Theme.critical : Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }
}
