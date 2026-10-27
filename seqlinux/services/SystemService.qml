// Shared native hardware state and explicit actions for audio, power and connectivity.
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Scope {
    id: root

    signal audioOsdRequested(real volume, bool muted)
    property bool audioOsdReady: false

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool audioAvailable: audioSink !== null && audioSink !== undefined && audioSink.audio
                                           !== null
    readonly property real volume: audioAvailable ? audioSink.audio.volume : 0
    readonly property bool muted: audioAvailable ? audioSink.audio.muted : false
    readonly property string audioDevice: audioAvailable ? (audioSink.description || audioSink.nickname
                                                            || audioSink.name) : "No audio device"
    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property bool microphoneAvailable: audioSource !== null && audioSource !== undefined
                                                && audioSource.audio !== null
    readonly property real microphoneVolume: microphoneAvailable ? audioSource.audio.volume : 0
    readonly property bool microphoneMuted: microphoneAvailable ? audioSource.audio.muted : false
    readonly property var outputs: Pipewire.nodes.values.filter(function (node) {
        return node.audio && node.isSink && !node.isStream
    })
    readonly property var inputs: Pipewire.nodes.values.filter(function (node) {
        return node.audio && !node.isSink && !node.isStream
    })
    readonly property var audioStreams: Pipewire.nodes.values.filter(function (node) {
        return node.audio && node.isStream
    })

    readonly property var battery: UPower.displayDevice
    readonly property bool batteryAvailable: battery !== null && battery !== undefined && battery.ready
                                             && battery.isPresent && battery.isLaptopBattery
    readonly property int batteryPercent: batteryAvailable ? Math.round(battery.percentage * 100) : 0
    readonly property bool batteryCharging: batteryAvailable && (battery.state === UPowerDeviceState.Charging
                                                                 || battery.state
                                                                 === UPowerDeviceState.FullyCharged)

    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothAvailable: bluetoothAdapter !== null && bluetoothAdapter !== undefined
    readonly property bool bluetoothEnabled: bluetoothAvailable && bluetoothAdapter.enabled
    readonly property int bluetoothConnectedCount: connectedBluetoothDevices()

    readonly property bool wifiAvailable: findWifiDevice() !== null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property string networkName: activeNetworkName()
    readonly property bool networkConnected: networkName !== ""

    PwObjectTracker {
        objects: root.outputs.concat(root.inputs).concat(root.audioStreams)
    }

    Connections {
        target: root.audioAvailable ? root.audioSink.audio : null
        function onVolumesChanged() {
            if (root.audioOsdReady)
                root.audioOsdRequested(root.volume, root.muted)
        }
        function onMutedChanged() {
            if (root.audioOsdReady)
                root.audioOsdRequested(root.volume, root.muted)
        }
    }

    Timer {
        interval: 800
        running: root.audioAvailable
        onTriggered: root.audioOsdReady = true
    }

    function values(model) {
        return model && model.values ? model.values : []
    }

    function findWifiDevice() {
        var devices = values(Networking.devices)
        for (var i = 0; i < devices.length; ++i) {
            if (devices[i].type === DeviceType.Wifi)
                return devices[i]
        }
        return null
    }

    function activeNetworkName() {
        var devices = values(Networking.devices)
        for (var i = 0; i < devices.length; ++i) {
            var device = devices[i]
            if (device.type === DeviceType.Wired && device.connected)
                return "Ethernet"
            var networks = values(device.networks)
            for (var j = 0; j < networks.length; ++j) {
                if (networks[j].connected)
                    return networks[j].name
            }
        }
        return ""
    }

    function connectedBluetoothDevices() {
        var devices = values(Bluetooth.devices)
        var count = 0
        for (var i = 0; i < devices.length; ++i) {
            if (devices[i].connected)
                ++count
        }
        return count
    }

    function toggleMute() {
        if (audioAvailable)
            audioSink.audio.muted = !audioSink.audio.muted
    }

    function setVolume(value) {
        if (audioAvailable)
            audioSink.audio.volume = Math.max(0, Math.min(1, value))
    }

    function selectOutput(node) {
        if (node && node.audio && !node.isStream)
            Pipewire.preferredDefaultAudioSink = node
    }
    function selectInput(node) {
        if (node && node.audio && !node.isStream)
            Pipewire.preferredDefaultAudioSource = node
    }
    function setMicrophoneVolume(value) {
        if (microphoneAvailable)
            audioSource.audio.volume = Math.max(0, Math.min(1, value))
    }
    function toggleMicrophone() {
        if (microphoneAvailable)
            audioSource.audio.muted = !audioSource.audio.muted
    }

    function toggleWifi() {
        if (wifiAvailable)
            Networking.wifiEnabled = !Networking.wifiEnabled
    }

    function toggleBluetooth() {
        if (bluetoothAvailable)
            bluetoothAdapter.enabled = !bluetoothAdapter.enabled
    }
}
