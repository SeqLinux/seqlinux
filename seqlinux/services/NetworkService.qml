// Native NetworkManager/Wi-Fi state and actions; do not persist or log credentials.
import QtQuick
import Quickshell
import Quickshell.Networking

Scope {
    id: root
    property bool scanning: false
    property var selectedNetwork: null
    property string status: ""
    property alias profileService: profiles
    NetworkProfileService {
        id: profiles
    }
    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(function (device) {
        return device.type === DeviceType.Wifi
    }) || null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var networks: wifiDevice ? wifiDevice.networks.values.slice().sort(function (a, b) {
        return Number(b.connected) - Number(a.connected) || b.signalStrength - a.signalStrength
    }) : []
    readonly property string connectivity: NetworkConnectivity.toString(Networking.connectivity)
    readonly property var wiredDevices: devices.filter(function (device) {
        return device.type === DeviceType.Wired
    })
    function setWifi(enabled) {
        Networking.wifiEnabled = enabled
    }
    function choose(network) {
        selectedNetwork = network
        status = ""
    }
    function connect(password) {
        var network = selectedNetwork
        if (!network || network.stateChanging)
            return
        if (network.known || network.security === WifiSecurityType.Open || network.security
                === WifiSecurityType.Owe) {
            network.connect()
        } else if ([WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk, WifiSecurityType.Sae].indexOf(
                       network.security) >= 0) {
            if (!((password.length >= 8 && password.length <= 63) || /^[0-9a-fA-F]{64}$/.test(password))) {
                status = "Enter a valid Wi-Fi password (8–63 characters)."
                return
            }
            network.connectWithPsk(password)
        } else {
            status = "This network needs enterprise authentication. Saved enterprise profiles can be connected here."
            return
        }
        status = "Connecting to " + network.name + "…"
    }
    function disconnect() {
        if (selectedNetwork)
            selectedNetwork.disconnect()
    }
    function forget() {
        if (selectedNetwork && !selectedNetwork.connected)
            selectedNetwork.forget()
    }
    Connections {
        target: root.selectedNetwork
        function onConnectionFailed(reason) {
            root.status = "Connection failed: " + ConnectionFailReason.toString(reason)
            console.warn("SeqShell network:", root.status)
        }
        function onConnectedChanged() {
            if (root.selectedNetwork && root.selectedNetwork.connected)
                root.status = "Connected to " + root.selectedNetwork.name
        }
    }
    onWifiDeviceChanged: if (wifiDevice)
                             wifiDevice.scannerEnabled = scanning
    onScanningChanged: if (wifiDevice)
                           wifiDevice.scannerEnabled = scanning
}
