import QtQuick
import QtQuick.Layouts
import QtTest
import Quickshell
import "seqlinux/settings"

ShellRoot {
    QtObject {
        id: backend
        property var data: ({available: true, requested: "auto", effective: "software",
                             virtualization: "oracle", drivers: ["vmwgfx"], reason: "TEST FIXTURE"})
        property bool busy: false
        property string action: ""
        property var payload: ({})
        function refresh() {}
        function perform(name, value) { action = name; payload = value; return true }
    }
    FloatingWindow {
        id: window
        visible: true
        implicitWidth: 760
        implicitHeight: 520
        color: "#121613"
        RenderingSettings { id: page; anchors.fill: parent; anchors.margins: 20; service: backend }
        TestCase {
        name: "RenderingPreferences"
        when: window.visible
        function initTestCase() {
            failOnWarning(/.*ReferenceError.*/)
            failOnWarning(/.*Binding loop.*/)
            page.Window.window.requestActivate()
        }
        function test_01_selection_saves_only_an_allowlisted_mode() {
            const selection = findChild(page, "rendering-mode")
            selection.forceActiveFocus()
            keyClick(Qt.Key_Down)
            compare(selection.currentIndex, 1)
            mouseClick(findChild(page, "rendering-save"))
            compare(backend.action, "apply")
            compare(backend.payload.mode, "gpu")
            console.log("PASS: Rendering UI saves selected GPU mode")
        }
        function test_02_restart_is_an_explicit_separate_action() {
            mouseClick(findChild(page, "rendering-restart"))
            compare(backend.action, "restart")
            compare(Object.keys(backend.payload).length, 0)
            console.log("PASS: Rendering UI restart is explicit")
        }
        function test_03_missing_helper_disables_mutation_controls() {
            backend.data = {available: false, requested: "auto", effective: "not installed"}
            verify(!findChild(page, "rendering-save").enabled)
            verify(!findChild(page, "rendering-restart").enabled)
            console.log("PASS: Rendering UI disables missing-helper actions")
        }
        function cleanupTestCase() { Qt.quit() }
        }
    }
}
