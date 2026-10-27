pragma Singleton
import QtQuick

QtObject {
    // One registry drives both settings controls and panel module discovery.
    function moduleById(id) {
        return modules.find(function (module) {
            return module.id === id
        })
    }

    function fieldByKey(key) {
        for (var section of sections) {
            var field = section.fields.find(function (item) {
                return item.key === key
            })
            if (field)
                return field
        }
        var module = modules.find(function (item) {
            return item.key === key
        })
        return module ? {
                            key: key,
                            kind: "bool"
                        } : null
    }

    function orderedModules() {
        // Preserve user order, discard obsolete IDs and append newly shipped modules.
        var ids = Preferences.moduleOrder.split(",").filter(function (id, index, all) {
            return !!moduleById(id) && all.indexOf(id) === index
        })
        for (var module of modules) {
            if (ids.indexOf(module.id) < 0)
                ids.push(module.id)
        }
        return ids.map(moduleById)
    }

    function enabledModuleCount() {
        return orderedModules().filter(function (module) {
            return Preferences[module.key]
        }).length
    }
    readonly property var accents: ["#72db85", "#70dcc1", "#48b976", "#badb72", "#56b6f7", "#7b9cff",
        "#a78bfa", "#c792ea", "#ee85b5", "#f17f79", "#f1ad6b", "#f1d36b", "#e5ece8", "#00c7b7", "#d4b9a5",
        "#8bb6a6"]
    readonly property var modules: [
        {
            id: "network",
            key: "showNetwork",
            title: "Network / Wi-Fi",
            icon: "󰖩"
        },
        {
            id: "bluetooth",
            key: "showBluetooth",
            title: "Bluetooth",
            icon: "󰂯"
        },
        {
            id: "volume",
            key: "showVolume",
            title: "Sound output",
            icon: "󰕾"
        },
        {
            id: "microphone",
            key: "showMicrophone",
            title: "Microphone",
            icon: "󰍬"
        },
        {
            id: "brightness",
            key: "showBrightness",
            title: "Brightness",
            icon: "󰃠"
        },
        {
            id: "battery",
            key: "showBattery",
            title: "Battery",
            icon: "󰁹"
        },
        {
            id: "keyboard",
            key: "showKeyboard",
            title: "Keyboard language",
            icon: "󰌌"
        },
        {
            id: "cpu",
            key: "showCpu",
            title: "CPU usage",
            icon: "󰍛"
        },
        {
            id: "memory",
            key: "showMemory",
            title: "Memory usage",
            icon: "󰘚"
        },
        {
            id: "notifications",
            key: "showNotifications",
            title: "Notifications",
            icon: "󰂚"
        },
        {
            id: "launcher",
            key: "showLauncherButton",
            title: "Applications button",
            icon: "󰍉"
        },
        {
            id: "settings",
            key: "showSettingsButton",
            title: "Shell settings button",
            icon: "󰒓"
        },
        {
            id: "lock",
            key: "showLockButton",
            title: "Lock button",
            icon: "󰌾"
        }
    ]
    readonly property var sections: [
        {
            key: "rendering",
            title: "Rendering",
            icon: "󰢮",
            fields: []
        },
        {
            key: "about",
            title: "About",
            icon: "󰋼",
            fields: []
        },
        {
            key: "wallpapers",
            title: "Wallpaper",
            icon: "󰸉",
            fields: []
        },
        {
            key: "illumination",
            title: "Lighting",
            icon: "󰌵",
            fields: []
        },
        {
            key: "displays",
            title: "Displays",
            icon: "󰍹",
            fields: []
        },
        {
            key: "users",
            title: "Users",
            icon: "󰀄",
            fields: []
        },
        {
            key: "bluetooth",
            title: "Bluetooth",
            icon: "󰂯",
            fields: []
        },
        {
            key: "shortcuts",
            title: "Shortcuts",
            icon: "󰌌",
            fields: [
                {
                    key: "superTapAction",
                    title: "Super tap",
                    kind: "choice",
                    labels: ["Application search", "Seq Menu", "Control Center", "SeqShell settings",
                        "No binding"],
                    values: ["launcher", "menu", "controlcenter", "settings", "none"]
                }
            ]
        },
        {
            key: "lock",
            title: "Lock & Sleep",
            icon: "󰌾",
            fields: [
                {
                    key: "lockBackground",
                    title: "Background",
                    kind: "choice",
                    labels: ["Desktop wallpaper", "Solid color", "Custom image"],
                    values: ["wallpaper", "solid", "custom"]
                },
                {
                    key: "lockBlur",
                    title: "Blur wallpaper",
                    kind: "bool"
                },
                {
                    key: "lockDim",
                    title: "Background dimming",
                    kind: "range",
                    min: 20,
                    max: 95,
                    unit: "%"
                },
                {
                    key: "lockShowClock",
                    title: "Show clock",
                    kind: "bool"
                },
                {
                    key: "lockClockSize",
                    title: "Clock size",
                    kind: "range",
                    min: 40,
                    max: 110,
                    unit: "px"
                },
                {
                    key: "lockShowDate",
                    title: "Show date",
                    kind: "bool"
                },
                {
                    key: "lockShowUser",
                    title: "Show username",
                    kind: "bool"
                },
                {
                    key: "lockShowLayout",
                    title: "Show keyboard layout",
                    kind: "bool"
                }
            ]
        },
        {
            key: "storage",
            title: "Disks",
            icon: "󰋊",
            fields: []
        },
        {
            key: "appearance",
            title: "Appearance",
            icon: "󰏘",
            fields: [
                {
                    key: "accent",
                    title: "Accent color",
                    description: "Choose a swatch or enter any RGB hex color.",
                    kind: "color"
                },
                {
                    key: "backgroundColor",
                    title: "Panel background",
                    kind: "choice",
                    labels: ["Seq Charcoal", "Black", "Slate", "Midnight", "Forest", "Plum"],
                    values: ["#121613", "#101010", "#1c2026", "#141b2a", "#12241c", "#241a29"]
                },
                {
                    key: "opacity",
                    title: "Panel opacity",
                    kind: "range",
                    min: 0.75,
                    max: 1,
                    step: 0.01,
                    unit: "%"
                },
                {
                    key: "cornerRadius",
                    title: "Corner radius",
                    kind: "range",
                    min: 0,
                    max: 24,
                    unit: " px"
                },
                {
                    key: "animations",
                    title: "Smooth animations",
                    kind: "bool"
                },
                {
                    key: "fontFamily",
                    title: "Interface font",
                    kind: "choice",
                    labels: ["Noto Sans", "DejaVu Sans", "Sans Serif"],
                    values: ["Noto Sans", "DejaVu Sans", "Sans Serif"]
                }
            ]
        },
        {
            key: "panel",
            title: "Panel & clock",
            icon: "󰒮",
            fields: [
                {
                    key: "barHeight",
                    title: "Panel height",
                    kind: "range",
                    min: 40,
                    max: 64,
                    unit: " px"
                },
                {
                    key: "barMargin",
                    title: "Screen edge margin",
                    kind: "range",
                    min: 0,
                    max: 24,
                    unit: " px"
                },
                {
                    key: "panelSpacing",
                    title: "Module spacing",
                    kind: "range",
                    min: 0,
                    max: 12,
                    unit: " px"
                },
                {
                    key: "showDate",
                    title: "Date next to the clock",
                    kind: "bool"
                },
                {
                    key: "clock24h",
                    title: "24-hour clock",
                    kind: "bool"
                },
                {
                    key: "clockSeconds",
                    title: "Show seconds",
                    kind: "bool"
                },
                {
                    key: "showWorkspaces",
                    title: "Workspaces",
                    kind: "bool"
                },
                {
                    key: "showTray",
                    title: "System tray",
                    kind: "bool"
                },
                {
                    key: "showMedia",
                    title: "Media controls",
                    kind: "bool"
                },
                {
                    key: "mediaArtist",
                    title: "Artist in the media pill",
                    kind: "bool"
                },
                {
                    key: "indicatorLabels",
                    title: "Indicator labels",
                    kind: "bool"
                }
            ]
        },
        {
            key: "widgets",
            title: "Panel modules",
            icon: "󰐱",
            fields: []
        },
        {
            key: "tray",
            title: "System tray",
            icon: "󰀻",
            fields: []
        },
        {
            key: "calendar",
            title: "Calendar",
            icon: "󰃭",
            fields: [
                {
                    key: "calendarWeekStart",
                    title: "First day of the week",
                    kind: "choice",
                    labels: ["Monday", "Sunday"],
                    values: [1, 0]
                },
                {
                    key: "calendarWeekNumbers",
                    title: "ISO week numbers",
                    kind: "bool"
                }
            ]
        },
        {
            key: "keyboard",
            title: "Keyboard",
            icon: "󰌌",
            fields: []
        },
        {
            key: "sound",
            title: "Sound",
            icon: "󰕾",
            fields: []
        },
        {
            key: "network",
            title: "Internet & Wi-Fi",
            icon: "󰖩",
            fields: []
        },
        {
            key: "profiles",
            title: "IP & DNS",
            icon: "󰈀",
            fields: []
        },
        {
            key: "launcher",
            title: "Applications",
            icon: "󰍉",
            fields: [
                {
                    key: "launcherWidth",
                    title: "Launcher width",
                    kind: "range",
                    min: 420,
                    max: 800,
                    step: 20,
                    unit: " px"
                },
                {
                    key: "launcherRows",
                    title: "Visible rows",
                    kind: "range",
                    min: 4,
                    max: 10
                },
                {
                    key: "launcherDescriptions",
                    title: "Application descriptions",
                    kind: "bool"
                },
                {
                    key: "launcherIcons",
                    title: "Application icons",
                    kind: "bool"
                }
            ]
        },
        {
            key: "osd",
            title: "OSD",
            icon: "󰃠",
            fields: [
                {
                    key: "volumeOsd",
                    title: "Volume and mute indicator",
                    kind: "bool"
                },
                {
                    key: "brightnessOsd",
                    title: "Brightness indicator",
                    kind: "bool"
                },
                {
                    key: "osdTop",
                    title: "Show at the top of the screen",
                    kind: "bool"
                },
                {
                    key: "osdDuration",
                    title: "Display duration",
                    kind: "range",
                    min: 700,
                    max: 4000,
                    step: 100,
                    unit: " ms"
                },
                {
                    key: "osdMargin",
                    title: "Screen edge offset",
                    kind: "range",
                    min: 16,
                    max: 160,
                    step: 4,
                    unit: " px"
                }
            ]
        },
        {
            key: "notifications",
            title: "Notifications",
            icon: "󰂚",
            fields: [
                {
                    key: "notificationTimeout",
                    title: "Popup duration",
                    description:
                    "Applications can request their own timeout. Critical notifications stay until dismissed.",
                    kind: "range",
                    min: 2,
                    max: 15,
                    unit: " s"
                },
                {
                    key: "notificationWidth",
                    title: "Popup width",
                    kind: "range",
                    min: 300,
                    max: 480,
                    step: 10,
                    unit: " px"
                },
                {
                    key: "notificationPosition",
                    title: "Popup position",
                    kind: "choice",
                    labels: ["Right", "Left", "Center"],
                    values: ["right", "left", "center"]
                },
                {
                    key: "notificationGrouping",
                    title: "Group by application",
                    kind: "bool"
                }
            ]
        }
    ]
}
