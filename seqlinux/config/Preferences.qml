pragma Singleton

import QtCore
import Quickshell

Settings {
    id: root
    // Persist only per-user shell preferences; never modify system-wide settings.
    location: "file://" + (Quickshell.env("SEQSHELL_SETTINGS_PATH") || (Quickshell.env("XDG_CONFIG_HOME")
                                                                        || Quickshell.env("HOME")
                                                                        + "/.config")
                           + "/seqlinux/seqshell.ini")
    category: "SeqShell"

    property string accent: "#72db85"
    property string backgroundColor: "#121613"
    property real opacity: 0.96
    property bool animations: true
    property int cornerRadius: 16
    property string fontFamily: "Noto Sans"
    property int barHeight: 46
    property int barMargin: 10
    property bool showDate: true
    property bool clock24h: true
    property bool clockSeconds: false
    property bool showWorkspaces: true
    property bool showTray: true
    property string hiddenTrayItems: "[]"
    property int calendarWeekStart: 1
    property bool calendarWeekNumbers: false
    property bool showMedia: true
    property bool showBattery: false
    property bool indicatorLabels: true
    property bool showNetwork: true
    property bool showBluetooth: true
    property bool showVolume: true
    property bool showNotifications: true
    property bool showKeyboard: true
    property bool showCpu: false
    property bool showMemory: false
    property bool showMicrophone: false
    property bool showBrightness: false
    property bool showLauncherButton: false
    property bool showSettingsButton: false
    property bool showLockButton: false
    property string moduleOrder:
        "network,bluetooth,volume,microphone,brightness,battery,keyboard,cpu,memory,notifications,launcher,settings,lock"
    property string pinnedApps: "[]"
    property bool keyboardManaged: false
    property string keyboardLayouts: ""
    property string keyboardOptions: "grp:win_space_toggle"
    property bool osdTop: false
    property bool mediaArtist: true
    property bool launcherIcons: true
    property int panelSpacing: 4
    property int launcherWidth: 640
    property int launcherRows: 8
    property bool launcherDescriptions: true
    property bool volumeOsd: true
    property bool brightnessOsd: true
    property int osdDuration: 1300
    property int osdMargin: 64
    property int notificationTimeout: 6
    property int notificationWidth: 380
    property string notificationPosition: "right"
    property bool notificationGrouping: true
    property string superTapAction: "launcher"
    property bool lockShowClock: true
    property bool lockShowDate: true
    property bool lockShowUser: true
    property bool lockShowLayout: true
    property bool lockBlur: true
    property string lockBackground: "wallpaper"
    property string lockWallpaper: ""
    property int lockDim: 65
    property int lockClockSize: 76

    function defaults() {
        return {
            accent: "#72db85",
            backgroundColor: "#121613",
            opacity: 0.96,
            animations: true,
            cornerRadius: 16,
            fontFamily: "Noto Sans",
            barHeight: 46,
            barMargin: 10,
            showDate: true,
            clock24h: true,
            clockSeconds: false,
            showWorkspaces: true,
            showTray: true,
            hiddenTrayItems: "[]",
            calendarWeekStart: 1,
            calendarWeekNumbers: false,
            showMedia: true,
            showBattery: false,
            indicatorLabels: true,
            launcherWidth: 640,
            launcherRows: 8,
            launcherDescriptions: true,
            volumeOsd: true,
            brightnessOsd: true,
            osdDuration: 1300,
            osdMargin: 64,
            notificationTimeout: 6,
            notificationWidth: 380,
            notificationPosition: "right",
            notificationGrouping: true,
            showNetwork: true,
            showBluetooth: true,
            showVolume: true,
            showNotifications: true,
            showKeyboard: true,
            showCpu: false,
            showMemory: false,
            showMicrophone: false,
            showBrightness: false,
            showLauncherButton: false,
            showSettingsButton: false,
            showLockButton: false,
            moduleOrder:
            "network,bluetooth,volume,microphone,brightness,battery,keyboard,cpu,memory,notifications,launcher,settings,lock",
            pinnedApps: "[]",
            keyboardManaged: false,
            keyboardLayouts: "",
            keyboardOptions: "grp:win_space_toggle",
            osdTop: false,
            mediaArtist: true,
            launcherIcons: true,
            panelSpacing: 4,
            superTapAction: "launcher",
            lockShowClock: true,
            lockShowDate: true,
            lockShowUser: true,
            lockShowLayout: true,
            lockBlur: true,
            lockBackground: "wallpaper",
            lockWallpaper: "",
            lockDim: 65,
            lockClockSize: 76
        }
    }

    function reset() {
        var values = defaults()
        for (var key in values)
            root[key] = values[key]
        sync()
    }
}
