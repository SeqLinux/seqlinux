// Idle policy is separate from lock appearance; neither can unlock a live session.
import QtQuick
import QtQuick.Layouts
import "../components"
import "../config"

ColumnLayout {
    id: root
    required property var service
    signal edited(string key, var value)
    signal previewRequested
    signal lockRequested
    spacing: 8
    IdleSettings {
        Layout.fillWidth: true
        service: root.service
    }
    Text {
        Layout.fillWidth: true
        text: "LOCK SCREEN APPEARANCE"
        color: Theme.textMuted
        font.pixelSize: 11
        font.weight: Font.DemiBold
        Layout.topMargin: 12
    }
    Text {
        Layout.fillWidth: true
        text: "Seq Lock uses a real Wayland session lock and your system login authentication. No password bypass, timed unlock or unlock command is available. Changes apply the next time you lock."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    ActionButton {
        text: "Preview lock screen"
        onClicked: root.previewRequested()
    }
    ActionButton {
        text: "Lock now"
        onClicked: root.lockRequested()
    }
    ActionButton {
        visible: Preferences.lockBackground === "custom"
        text: "Choose lock image…"
        onClicked: images.open()
    }
    ImageBrowser {
        id: images
        Layout.fillWidth: true
        onChosen: function (url) {
            root.edited("lockWallpaper", url)
        }
    }
    Text {
        visible: Preferences.lockBackground === "custom"
        Layout.fillWidth: true
        text: Preferences.lockWallpaper || "Choose an image; unavailable images use a solid background."
        wrapMode: Text.WrapAnywhere
        color: Theme.textMuted
        font.pixelSize: 11
    }
}
