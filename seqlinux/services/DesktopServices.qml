import QtQuick
import Quickshell
import Quickshell.Hyprland

// Shared feature services; views refresh on opening rather than running shell timers.
Scope {
    id: root
    property alias about: aboutBackend
    property alias rendering: renderingBackend
    property alias wallpapers: wallpaperBackend
    property alias illumination: lightingBackend
    property alias displays: displayBackend
    property alias shortcuts: shortcutBackend
    property alias storage: diskBackend
    property alias users: userBackend
    property alias idle: idleBackend

    DesktopFeatureService {
        id: aboutBackend
        feature: "about"
    }
    DesktopFeatureService {
        id: renderingBackend
        feature: "rendering"
    }
    DesktopFeatureService {
        id: wallpaperBackend
        feature: "wallpapers"
    }
    DesktopFeatureService {
        id: lightingBackend
        feature: "illumination"
    }
    DesktopFeatureService {
        id: displayBackend
        feature: "displays"
    }
    DesktopFeatureService {
        id: shortcutBackend
        feature: "shortcuts"
    }
    DesktopFeatureService {
        id: diskBackend
        feature: "storage"
    }
    DesktopFeatureService {
        id: userBackend
        feature: "users"
    }
    DesktopFeatureService {
        id: idleBackend
        feature: "idle"
    }
    DesktopFeatureService {
        id: restoreBackend
        feature: "desktop"
    }

    function forSection(section) {
        const services = {
            about: aboutBackend,
            rendering: renderingBackend,
            wallpapers: wallpaperBackend,
            illumination: lightingBackend,
            displays: displayBackend,
            shortcuts: shortcutBackend,
            storage: diskBackend,
            users: userBackend,
            lock: idleBackend
        }
        return services[section] || null
    }

    Timer {
        id: restoreDelay
        interval: 2000
        running: !Quickshell.env("SEQSHELL_SETTINGS_PATH")
        onTriggered: restoreBackend.perform("restore", {})
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitorremoved", "monitoraddedv2", "configreloaded"].indexOf(event.name)
                    >= 0)
                displayRefresh.restart()
            if (["monitoradded", "monitorremoved", "configreloaded"].indexOf(event.name) >= 0 &&
                    !Quickshell.env("SEQSHELL_SETTINGS_PATH"))
                restoreDelay.restart()
        }
    }
    Timer {
        id: displayRefresh
        interval: 350
        onTriggered: displayBackend.refresh()
    }
}
