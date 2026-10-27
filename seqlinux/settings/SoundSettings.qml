// Native output/input selection and application mixer; all mutations are user initiated.
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

ColumnLayout {
    id: root
    required property var service
    spacing: 8
    Text {
        text: "Output device"
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }
    Repeater {
        model: root.service.outputs
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.description || modelData.nickname || modelData.name
            subtitle: root.service.audioSink === modelData ? "Default output" : "Click to make default"
            icon: "󰕾"
            active: root.service.audioSink === modelData
            onClicked: root.service.selectOutput(modelData)
        }
    }
    Text {
        visible: root.service.outputs.length === 0
        text: "No output device available"
        color: Theme.textMuted
        font.pixelSize: 12
    }
    ValueSlider {
        Layout.fillWidth: true
        title: "Output volume"
        icon: "󰕾"
        value: root.service.volume
        available: root.service.audioAvailable
        onValueEdited: function (value) {
            root.service.setVolume(value)
        }
    }
    ActionButton {
        text: root.service.muted ? "Unmute output" : "Mute output"
        enabled: root.service.audioAvailable
        onClicked: root.service.toggleMute()
    }
    Text {
        text: "Input device"
        Layout.topMargin: 12
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }
    Repeater {
        model: root.service.inputs
        delegate: MenuAction {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.description || modelData.nickname || modelData.name
            subtitle: root.service.audioSource === modelData ? "Default microphone" : "Click to make default"
            icon: "󰍬"
            active: root.service.audioSource === modelData
            onClicked: root.service.selectInput(modelData)
        }
    }
    ValueSlider {
        Layout.fillWidth: true
        title: "Microphone volume"
        icon: "󰍬"
        value: root.service.microphoneVolume
        available: root.service.microphoneAvailable
        onValueEdited: function (value) {
            root.service.setMicrophoneVolume(value)
        }
    }
    ActionButton {
        text: root.service.microphoneMuted ? "Unmute microphone" : "Mute microphone"
        enabled: root.service.microphoneAvailable
        onClicked: root.service.toggleMicrophone()
    }
    Text {
        text: "Application mixer"
        Layout.topMargin: 12
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }
    Text {
        visible: root.service.audioStreams.length === 0
        text: "Audio applications appear here while running."
        color: Theme.textMuted
        font.family: Theme.uiFont
        font.pixelSize: 11
    }
    Repeater {
        model: root.service.audioStreams
        delegate: ColumnLayout {
            required property var modelData
            Layout.fillWidth: true
            ValueSlider {
                Layout.fillWidth: true
                title: parent.modelData.description || parent.modelData.name
                icon: "󰎆"
                value: parent.modelData.audio.volume
                onValueEdited: function (value) {
                    parent.modelData.audio.volume = value
                }
            }
            ActionButton {
                text: parent.modelData.audio.muted ? "Unmute" : "Mute"
                onClicked: parent.modelData.audio.muted = !parent.modelData.audio.muted
            }
        }
    }
}
