import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    id: root
    property string username: ""
    property string layout: ""
    property var wallpapers: ({})
    function nextLayout() {
        if (!switchLayout.running)
            switchLayout.running = true
    }
    Process {
        id: switchLayout
        command: ["hyprctl", "switchxkblayout", "all", "next"]
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.error("Seq Lock layout:", text.trim())
        }
    }
    Process {
        command: ["id", "-un"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.username = text.trim()
        }
    }
    Process {
        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const devices = JSON.parse(text).keyboards || []
                    const physical = devices.filter(function (device) {
                        return !/(video-bus|power-button|sleep-button|extra-buttons)/.test(device.name)
                    })
                    const keyboard = physical.find(function (device) {
                        return device.main
                    }) || physical[0] || devices[0]
                    root.layout = keyboard ? keyboard.active_keymap : ""
                } catch (error) {
                    console.error("Seq Lock: cannot read keyboard layout", error)
                }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout")
                root.layout = event.data.slice(event.data.indexOf(",") + 1)
        }
    }
    Process {
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const images = {}
                text.split("\n").forEach(function (line) {
                    const match = line.match(/(?:^|:\s*)([\w.-]+):.*currently displaying: image: (.+)$/)
                    if (match)
                        images[match[1]] = "file://" + encodeURI(match[2]).replace(/#/g, "%23").replace(/\?/g,
                                                                                                        "%3F")
                })
                root.wallpapers = images
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                                  console.warn("Seq Lock wallpaper:", text.trim())
        }
    }
}
