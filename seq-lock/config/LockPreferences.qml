pragma Singleton
import QtCore
import Quickshell

// Read the same style keys as SeqShell, in an independent locker process.
Settings {
    location: "file://" + (Quickshell.env("SEQSHELL_SETTINGS_PATH") || (Quickshell.env("XDG_CONFIG_HOME")
                                                                        || Quickshell.env("HOME")
                                                                        + "/.config")
                           + "/seqlinux/seqshell.ini")
    category: "SeqShell"
    property string accent: "#72db85"
    property string backgroundColor: "#121613"
    property string fontFamily: "Noto Sans"
    property bool clock24h: true
    property int cornerRadius: 16
    property bool lockShowClock: true
    property bool lockShowDate: true
    property bool lockShowUser: true
    property bool lockShowLayout: true
    property bool lockBlur: true
    property string lockBackground: "wallpaper"
    property string lockWallpaper: ""
    property int lockDim: 65
    property int lockClockSize: 76
}
