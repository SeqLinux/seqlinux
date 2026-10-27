import QtQuick
import QtTest
import ".." as Installer

Item {
    width: 1100
    height: 740
    QtObject {
        id: mock
        property var state: ({})
        property string connectedId: ""
        property bool receivedTestSecret: false
        property string disconnectedId: ""
        property int scans: 0
        function refresh() {}
        function scan() { scans++ }
        function setWifi(value) { state = Object.assign({}, state, {enabled: value}) }
        function connectWifi(id, secret) {
            connectedId = id
            receivedTestSecret = secret === "fixture42"
        }
        function disconnectWifi(id) { disconnectedId = id }
    }
    Installer.Main {
        id: app
        width: 1100
        height: 740
        animationsEnabled: false
        networkBackend: mock
    }
    TestCase {
        name: "InstallerNetworkUI"
        when: windowShown
        readonly property string wifiId: "/org/freedesktop/NetworkManager/Devices/3|/org/freedesktop/NetworkManager/AccessPoint/4"
        function dialog() { return findChild(app, "network-dialog") }
        function field(name) { return findChild(dialog().contentItem, name) }
        function initTestCase() {
            failOnWarning(/.*ReferenceError.*/)
            failOnWarning(/.*Unable to assign.*/)
            failOnWarning(/.*Binding loop.*/)
            app.requestActivate()
        }
        function init() {
            dialog().close()
            app.width = 1100
            app.height = 740
            mock.connectedId = ""
            mock.receivedTestSecret = false
            mock.disconnectedId = ""
            mock.state = {available: true, busy: false, enabled: true, hardwareEnabled: true,
                hasWifi: true, wired: false, connection: "", connectivity: 1, message: "",
                networks: [{id: wifiId, name: "<b>Fixture Wi-Fi</b>", device: "wlan0",
                    strength: 83, security: "wpa-psk", connected: false}]}
            wait(50)
            mouseClick(findChild(app.contentItem, "network-button"))
            tryCompare(dialog(), "opened", true)
        }
        function test_01_connect_and_clear_secret() {
            verify(!field("wifi-connect").enabled)
            mouseClick(field("wifi-" + wifiId))
            verify(field("wifi-password").visible)
            field("wifi-password").forceActiveFocus()
            for (let character of "fixture42") keyClick(character)
            verify(field("wifi-connect").enabled)
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/network-wifi-fixture.png")
            mouseClick(field("wifi-connect"))
            compare(mock.connectedId, wifiId)
            verify(mock.receivedTestSecret)
            compare(field("wifi-password").text, "")
            keyClick(Qt.Key_Escape)
            tryCompare(dialog(), "opened", false)
        }
        function test_02_escape_also_clears_unsubmitted_password() {
            mouseClick(field("wifi-" + wifiId))
            field("wifi-password").text = "fixture42"
            keyClick(Qt.Key_Escape)
            tryCompare(dialog(), "opened", false)
            compare(field("wifi-password").text, "")
        }
        function test_03_no_adapter_busy_and_compact_layout() {
            app.width = 880
            app.height = 620
            mock.state = Object.assign({}, mock.state, {hasWifi: false, networks: []})
            verify(!field("network-scan").enabled)
            verify(!field("network-wifi-toggle").enabled)
            verify(!field("wifi-connect").enabled)
            tryVerify(function () { return dialog().height <= app.height })
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/network-no-adapter.png")
            mock.state = Object.assign({}, mock.state, {busy: true})
            verify(!field("wifi-connect").enabled)
        }
        function test_04_connected_network_can_disconnect() {
            mock.state = Object.assign({}, mock.state, {connection: "Fixture Wi-Fi", connectivity: 4,
                networks: [{id: wifiId, name: "Fixture Wi-Fi", device: "wlan0",
                    strength: 83, security: "wpa-psk", connected: true}]})
            wait(50)
            mouseClick(field("wifi-" + wifiId))
            verify(!field("wifi-password").visible)
            verify(field("wifi-connect").enabled)
            mouseClick(field("wifi-connect"))
            compare(mock.disconnectedId, wifiId)
        }
        function cleanupTestCase() { app.close() }
    }
}
