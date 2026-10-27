pragma Singleton
import QtQuick

// A unique name avoids collision with Qt Quick's built-in Palette type.
QtObject {
    readonly property color background: "#090e18"
    readonly property color sidebar: "#0d1321"
    readonly property color surface: "#121b2a"
    readonly property color hover: "#1b2540"
    readonly property color border: "#253149"
    readonly property color accent: "#8588ff"
    readonly property color primary: "#5665e8"
    readonly property color selected: "#252e55"
    readonly property color text: "#edf0fa"
    readonly property color muted: "#99a6bd"
    readonly property color subtle: "#63728e"
    readonly property color warning: "#ebc587"
    readonly property color success: "#a3d4c4"
    readonly property string font: "Noto Sans"
    readonly property int radius: 10
}
