pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    required property var brightnessService
    readonly property bool thinkPad: service.data.isThinkPad === true
    readonly property var lightingDevices: thinkPad ? service.data.devices || [] : []
    spacing: 8
    onVisibleChanged: if (visible) {
                          service.refresh()
                          brightnessService.refresh()
                      }
    Text {
        visible: root.thinkPad && root.lightingDevices.length > 0
        Layout.fillWidth: true
        text: "ThinkPad Fn + Space remains controlled by firmware. These controls expose keyboard backlight and ThinkLight only, not power/mute indicator LEDs."
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    ValueSlider {
        Layout.fillWidth: true
        title: "Screen brightness"
        icon: "󰃠"
        value: root.brightnessService.value
        available: root.brightnessService.available
        onValueEdited: function (value) {
            root.brightnessService.setValue(value)
        }
    }
    Text {
        visible: root.thinkPad && root.lightingDevices.length === 0
        text: "No keyboard lighting device available"
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
    Repeater {
        model: root.lightingDevices
        ColumnLayout {
            id: deviceCard
            required property var modelData
            property int level: 0
            Layout.fillWidth: true
            Text {
                text: deviceCard.modelData.name + " · " + deviceCard.level + "/"
                      + deviceCard.modelData.maximum

                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 14
            }
            FileView {
                id: currentBrightness
                onLoaded: deviceCard.level = parseInt(currentBrightness.text()) || 0
                path: "/sys/class/leds/" + deviceCard.modelData.id + "/brightness"
                blockLoading: true
            }
            // Read sysfs through the native file API, not a shell command each second.
            Timer {
                interval: 1000
                repeat: true
                running: root.visible
                onTriggered: currentBrightness.reload()
            }
            RowLayout {
                visible: deviceCard.modelData.maximum <= 4
                Repeater {
                    model: deviceCard.modelData.maximum + 1
                    ActionButton {
                        required property int index
                        text: index === 0 ? "Off" : deviceCard.modelData.maximum === 2 ? (index === 1 ? "Low" :
                                                                                                        "High") : "On"
                        active: index === deviceCard.level
                        enabled: !root.service.busy
                        onClicked: root.service.perform("apply", {
                                                            id: deviceCard.modelData.id,
                                                            value: index
                                                        })
                    }
                }
            }
            ValueSlider {
                visible: deviceCard.modelData.maximum > 4
                Layout.fillWidth: true
                title: "Keyboard lighting"
                value: deviceCard.level / deviceCard.modelData.maximum
                onValueEdited: function (value) {
                    root.service.perform("apply", {
                                             id: deviceCard.modelData.id,
                                             value: Math.round(value * deviceCard.modelData.maximum)
                                         })
                }
            }
        }
    }
}
