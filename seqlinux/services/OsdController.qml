// Single owner of OSD state, target monitor and dismissal timing.
import Quickshell
import "../config"

Scope {
    property string icon: ""
    property string label: ""
    property real value: 0
    property int serial: 0
    property var targetScreen: null

    function showVolume(volume, muted, requestedScreen) {
        if (!Preferences.volumeOsd)
            return
        if (requestedScreen)
            targetScreen = requestedScreen
        value = volume
        icon = muted ? "󰖁" : volume < 0.34 ? "󰕿" : volume < 0.67 ? "󰖀" : "󰕾"
        label = muted ? "Muted" : "Volume  " + Math.round(volume * 100) + "%"
        serial++
    }

    function showBrightness(brightness, requestedScreen) {
        if (!Preferences.brightnessOsd)
            return
        if (requestedScreen)
            targetScreen = requestedScreen
        value = brightness
        icon = "󰃠"
        label = "Brightness  " + Math.round(brightness * 100) + "%"
        serial++
    }
}
