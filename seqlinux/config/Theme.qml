pragma Singleton

// Theme tokens derive from preferences; views must not duplicate palette literals.

import QtQuick

QtObject {
    readonly property color base: Preferences.backgroundColor
    readonly property color background: Qt.rgba(base.r, base.g, base.b, Preferences.opacity)
    readonly property color overlay: "#8a050706"
    readonly property color panel: background
    readonly property color surface: Qt.lighter(base, 1.35)
    readonly property color surfaceHover: Qt.lighter(base, 1.8)
    readonly property color surfacePressed: Qt.lighter(base, 2.1)
    readonly property color border: "#493d4a40"
    readonly property color text: "#f3f6f3"
    readonly property color textMuted: "#9aa39c"
    readonly property color accent: Preferences.accent
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.16)
    readonly property color warning: "#f1b86b"
    readonly property color critical: "#ef7373"

    readonly property string uiFont: Preferences.fontFamily
    readonly property string iconFont: "Symbols Nerd Font Mono"

    readonly property int barHeight: Math.max(40, Math.min(64, Preferences.barHeight))
    readonly property int radiusLarge: Math.max(0, Math.min(24, Preferences.cornerRadius))
    readonly property int radiusMedium: Math.round(radiusLarge * 0.7)
    readonly property int animationFast: Preferences.animations ? 120 : 0
    readonly property int animationNormal: Preferences.animations ? 180 : 0
    readonly property int animationSlow: Preferences.animations ? 240 : 0
}
