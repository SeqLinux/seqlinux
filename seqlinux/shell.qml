import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "controlcenter"
import "launcher"
import "menu"
import "osd"
import "services"
import "settings"
import "config"
import "calendar"
import "session"
import "components"

ShellRoot {
    id: root
    // Composition root: create shared backends once, then inject them into views.
    property bool previewMode: Quickshell.env("SEQSHELL_PREVIEW") === "1"

    SystemService {
        id: system
    }

    HyprlandService {
        id: hyprland
    }
    KeyboardService {
        id: keyboard
    }
    NetworkService {
        id: network
    }
    BluetoothService {
        id: bluetoothBackend
    }
    BluetoothPairing {
        service: bluetoothBackend
        targetScreen: hyprland.focusedScreen()
    }
    DisplayIdentify {
        id: displayLabels
        monitors: desktopBackends.displays.data.monitors || []
    }
    MetricsService {
        id: metrics
    }
    TrayService {
        id: trayBackend
    }
    DesktopServices {
        id: desktopBackends
    }
    SuperKeyService {
        id: superKeyBackend
    }
    LockService {
        id: lockBackend
    }
    SettingsController {
        id: preferencesController
        notificationAppearance: notificationStyler
    }
    CalendarPopup {
        id: calendarPopup
        previewMode: root.previewMode
    }

    BrightnessService {
        id: brightness
    }

    DndService {
        id: dnd
    }

    MediaService {
        id: media
    }

    NotificationService {
        id: notifications
    }

    NotificationAppearance {
        id: notificationStyler
        previewMode: root.previewMode
    }

    Connections {
        target: notifications
        function onDndChanged() {
            dnd.enabled = notifications.dnd
        }
    }

    SettingsPanel {
        id: shellSettings
        bluetoothService: bluetoothBackend
        onDisplayIdentifyRequested: displayLabels.show()
        onLockRequested: lockBackend.start(false)
        onLockPreviewRequested: lockBackend.start(true)
        notificationAppearance: notificationStyler
        notificationService: notifications
        systemService: system
        networkService: network
        keyboardService: keyboard
        trayService: trayBackend
        settingsController: preferencesController
        desktopServices: desktopBackends
        brightnessService: brightness
        onLegacyPanelRequested: Quickshell.execDetached([Quickshell.env("HOME")
                                                         + "/.local/bin/seqshell-session", "legacy"])
    }

    DeviceMenu {
        id: devicesPopup
        bluetoothService: bluetoothBackend
        systemService: system
        networkService: network
        previewMode: root.previewMode
        onSettingsRequested: function (screen, page) {
            shellSettings.show(screen, page)
        }
    }

    OsdController {
        id: osdState
    }

    Connections {
        target: system
        function onAudioOsdRequested(volume, muted) {
            osdState.showVolume(volume, muted, hyprland.focusedScreen())
        }
    }

    Connections {
        target: brightness
        function onOsdRequested(value) {
            osdState.showBrightness(value, hyprland.focusedScreen())
        }
    }

    Osd {
        controller: osdState
    }

    AppLauncher {
        id: appLauncher
    }

    SeqMenu {
        id: desktopMenu
        previewMode: root.previewMode
        onLauncherRequested: function (requestedScreen) {
            appLauncher.show(requestedScreen)
        }
        onSettingsRequested: function (requestedScreen) {
            shellSettings.show(requestedScreen, "appearance")
        }
        onLockRequested: lockBackend.start(false)
    }

    ControlCenter {
        id: quickControls
        systemService: system
        brightnessService: brightness
        dndService: dnd
        previewMode: root.previewMode
        onSettingsRequested: function (requestedScreen, section) {
            shellSettings.show(requestedScreen, section)
        }
        onDeviceMenuRequested: function (requestedScreen, page) {
            devicesPopup.show(requestedScreen, page)
        }
    }

    ShellIpc {
        compositor: hyprland
        keyboardService: keyboard
        networkService: network
        metricsService: metrics
        systemService: system
        deviceMenu: devicesPopup
        settingsPanel: shellSettings
        notificationAppearance: notificationStyler
        brightnessService: brightness
        launcher: appLauncher
        seqMenu: desktopMenu
        controlCenter: quickControls
        osdController: osdState
        calendar: calendarPopup
        trayService: trayBackend
        desktopServices: desktopBackends
        lockService: lockBackend
        bluetoothService: bluetoothBackend
    }

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property var modelData

            screen: modelData
            systemService: system
            hyprlandService: hyprland
            mediaService: media
            notificationService: notifications
            keyboardService: keyboard
            metricsService: metrics
            brightnessService: brightness
            trayService: trayBackend
            previewMode: root.previewMode
            onMenuRequested: desktopMenu.toggle(modelData)
            onSystemAreaRequested: quickControls.toggle(modelData)
            onCalendarRequested: calendarPopup.toggle(modelData)
            onModuleRequested: function (action) {
                if (action === "network")
                    devicesPopup.show(modelData, "network")
                else if (action === "bluetooth")
                    devicesPopup.show(modelData, "bluetooth")
                else if (action === "volume" || action === "microphone")
                    devicesPopup.show(modelData, "sound")
                else if (action === "keyboard")
                    keyboard.next()
                else if (action === "notifications")
                    notifications.openCenter()
                else if (action === "launcher")
                    appLauncher.toggle(modelData)
                else if (action === "settings")
                    shellSettings.show(modelData, "widgets")
                else if (action === "lock")
                    lockBackend.start(false)
                else
                    quickControls.toggle(modelData)
            }
        }
    }
}
