pragma Singleton
import QtQuick

// A unique name avoids collision with Qt Quick's built-in Palette type.
QtObject {
    readonly property color background: "#101715"
    readonly property color sidebar: "#141e1b"
    readonly property color surface: "#1a2823"
    readonly property color hover: "#24322a"
    readonly property color border: "#30483e"
    readonly property color accent: "#91e6b9"
    readonly property color primary: "#91e6b9"
    readonly property color primaryHover: "#abefbf"
    readonly property color primaryPressed: "#77cd95"
    readonly property color primaryText: "#102319"
    readonly property color heroDivider: "#527a66"
    readonly property color selected: "#213b31"
    readonly property color text: "#f1f6f2"
    readonly property color muted: "#a9b8ad"
    readonly property color subtle: "#8b9b90"
    readonly property color warning: "#f1c689"
    readonly property color success: "#91dab2"
    readonly property string font: "Noto Sans"
    readonly property int radius: 10
}
