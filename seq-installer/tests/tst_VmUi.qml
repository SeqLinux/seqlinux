import QtQuick
import QtTest
import ".." as Installer

Item {
    width: 1100
    height: 740
    QtObject {
        id: mock
        property bool ready: false
        property bool running: false
        property bool failed: false
        property bool completed: false
        property int stage: 0
        property string message: "Test fixture: environment blocked"
        property var disks: [
            {
                id: "fixture-vda",
                title: "Virtio test disk",
                detail: "TEST FIXTURE ONLY",
                size: 64,
                source: false,
                path: "/dev/vda"
            }
        ]
        property var receivedChoices: ({})
        property bool receivedTestPassword: false
        signal finished
        function refresh() {
        }
        function start(choices, secret) {
            receivedChoices = choices
            receivedTestPassword = secret === "x"
            running = true
            ready = false
            return true
        }
    }
    Installer.VmMain {
        id: app
        nativeBridge: mock
        diagnosticsBackend: diagnosticMock
        width: 1100
        height: 740
        animationsEnabled: false
    }
    QtObject {
        id: diagnosticMock
        property bool busy: false
        property string text: "TEST ONLY: package conflict. No command was executed."
        property string status: "Read-only diagnostic fixture"
        property string savedPath: ""
        property int reads: 0
        property int saves: 0
        property bool sending: false
        property string reportId: ""
        property string reportStatus: ""
        property string submittedReport: ""
        function report(failed, desktop, stage, includeLog) {
            const report = {result: failed ? "failure" : "success"}
            if (includeLog)
                report.diagnostic_log = text
            return JSON.stringify(report)
        }
        function resetReport() {
            reportId = ""
            submittedReport = ""
        }
        function sendReport(preview) {
            submittedReport = preview
            reportId = "test-report-id"
        }
        function refresh() { reads++ }
        function save() { saves++; savedPath = "/test-only/report.txt" }
    }
    TestCase {
        name: "InstallerVmUI"
        when: windowShown
        function initTestCase() {
            failOnWarning(/.*ReferenceError.*/)
            failOnWarning(/.*Binding loop.*/)
            app.requestActivate()
            wait(80)
        }
        function test_01_blocked_environment_has_no_enabled_install_path() {
            verify(!app.controller.isPreview)
            verify(!app.controller.canNext)
            verify(!app.controller.next())
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/vm-blocked.png")
        }
        function test_02_only_explicit_confirmation_can_start_vm_job() {
            mock.ready = true
            app.controller.installationMode = "erase"
            app.controller.bootloader = "systemd-boot"
            app.controller.step = 8
            app.controller.chooseDisk("fixture-vda")
            app.controller.username = "alex"
            for (let name of ["test-password", "confirm-password"]) {
                const field = findChild(app.contentItem, name)
                field.forceActiveFocus()
                keyClick("x")
            }
            verify(app.controller.next())
            compare(app.controller.step, 9)
            verify(!app.controller.next())
            verify(findChild(app.contentItem, "erase-device-confirmation") === null)
            compare(app.controller.exportChoices().eraseDevice, "/dev/vda")
            app.controller.reviewConfirmed = true
            verify(app.controller.canNext)
            app.controller.bootloader = "grub"
            verify(!app.controller.reviewConfirmed)
            findChild(app.contentItem, "review-confirmation").forceActiveFocus()
            keyClick(Qt.Key_Space)
            verify(app.controller.reviewConfirmed)
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/vm-summary-fixture.png")
            verify(app.controller.next())
            compare(app.controller.step, 10)
            verify(mock.receivedTestPassword)
            verify(mock.receivedChoices.confirmed)
            compare(mock.receivedChoices.eraseDevice, "/dev/vda")
            verify(typeof mock.receivedChoices.password === "undefined")
            compare(findChild(app.contentItem, "test-password").text, "")
            compare(findChild(app.contentItem, "confirm-password").text, "")
            app.close()
            verify(app.visible, "Closing is refused while a real-mode worker is running")
            mock.failed = true
            mock.running = false
            mock.message = "TEST FAILURE: no disk operation was performed"
            wait(30)
            compare(app.controller.step, 10)
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/vm-failure-fixture.png")
            const dialog = findChild(app.contentItem, "diagnostics-dialog")
            verify(dialog !== null)
            tryCompare(dialog, "opened", true)
            verify(diagnosticMock.reads > 0)
            dialog.close()
            tryCompare(dialog, "opened", false)
        }
        function test_03_preserved_region_is_explicit_and_payload_cannot_request_erasure() {
            mock.running = false
            app.controller.reset()
            mock.ready = true
            mock.disks = [{id: "fixture-gpt", title: "Windows fixture", path: "/dev/sda", size: 64,
                source: false, detail: "TEST FIXTURE", freeSpaces: [{id: "fixture-gap", startMiB: 12000,
                sizeMiB: 52000, title: "TEST unallocated"}]}]
            app.controller.step = 5
            app.controller.chooseDisk("fixture-gpt")
            compare(app.controller.installationMode, "preserve")
            compare(app.controller.bootloader, "grub")
            verify(!app.controller.canNext)
            const region = findChild(app.contentItem, "space-fixture-gap")
            verify(region !== null)
            mouseClick(region)
            verify(app.controller.canNext)
            compare(app.controller.exportChoices().spaceId, "fixture-gap")
            app.controller.step = 9
            const checkbox = findChild(app.contentItem, "review-confirmation")
            verify(checkbox.text.indexOf("only in the selected unallocated space") >= 0)
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/preserve-summary.png")
        }
        function test_05_report_preview_requires_confirmation() {
            for (const failed of [true, false]) {
                mock.failed = failed
                mock.completed = !failed
                app.controller.step = failed ? 10 : 11
                const diagnostics = findChild(app.contentItem, "diagnostics-dialog")
                if (diagnostics.visible)
                    diagnostics.close()
                const button = findChild(app.contentItem, failed ? "failure-report-button" : "success-report-button")
                tryVerify(() => button && button.visible)
                button.forceActiveFocus()
                keyClick(Qt.Key_Space)
                const dialog = findChild(app.contentItem, "report-dialog")
                tryCompare(dialog, "opened", true)
                const preview = findChild(dialog, "report-preview")
                compare(JSON.parse(preview.text).result, failed ? "failure" : "success")
                compare(diagnosticMock.submittedReport, "")
                verify(!("diagnostic_log" in JSON.parse(preview.text)))
                if (failed) {
                    const checkbox = findChild(dialog, "report-include-diagnostics")
                    checkbox.forceActiveFocus()
                    keyClick(Qt.Key_Space)
                    compare(JSON.parse(preview.text).diagnostic_log, diagnosticMock.text)
                }
                const send = findChild(dialog, "report-send")
                send.forceActiveFocus()
                keyClick(Qt.Key_Space)
                compare(diagnosticMock.submittedReport, preview.text)
                verify(!send.enabled)
                dialog.close()
                tryCompare(dialog, "opened", false)
            }
        }
        function cleanupTestCase() {
            app.close()
        }
        function test_04_diagnostics_are_read_only_and_report_can_be_saved() {
            const prior = JSON.stringify(mock.receivedChoices)
            mouseClick(findChild(app.contentItem, "diagnostics-button"))
            const dialog = findChild(app.contentItem, "diagnostics-dialog")
            tryCompare(dialog, "opened", true)
            const text = findChild(dialog, "diagnostics-text")
            verify(text.readOnly)
            verify(text.text.indexOf("package conflict") >= 0)
            mouseClick(findChild(dialog, "diagnostics-save"))
            compare(diagnosticMock.saves, 1)
            compare(JSON.stringify(mock.receivedChoices), prior)
            verify(!mock.running)
            dialog.close()
            tryCompare(dialog, "opened", false)
        }
    }
}
