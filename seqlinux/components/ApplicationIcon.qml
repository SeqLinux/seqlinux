// Desktop entries may use absolute icon files or names absent from the theme.
// Keep a bundled fallback so a fresh system never displays a missing texture.
import QtQuick
import Quickshell
import Quickshell.Widgets

IconImage {
    required property string iconName
    source: iconName.startsWith("/")
            ? "file://" + encodeURIComponent(iconName).replace(/%2F/g, "/")
            : Quickshell.hasThemeIcon(iconName)
              ? Quickshell.iconPath(iconName) : Qt.resolvedUrl("../assets/application.svg")
}
