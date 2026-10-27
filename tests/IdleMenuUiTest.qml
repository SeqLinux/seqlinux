// Stage as shell.qml beside seqlinux/. No real session action is executed here.
import QtQuick
import QtTest
import Quickshell
import "seqlinux/settings"
import "seqlinux/menu"
import "seqlinux/services"

ShellRoot {
    QtObject {
        id: backend
        property bool busy: false
        property int calls: 0
        property var data: ({available: true, lockMinutes: 5, displayMinutes: 10, suspendMinutes: 0, lockBeforeSleep: true})
        function perform(action, payload) { calls++; return true }
    }
    SessionActions { id: actions }
    SeqMenu { id: menu }
    FloatingWindow {
        id: window
        visible: true
        implicitWidth: 640
        implicitHeight: 780
        IdleSettings { id: editor; width: 600; service: backend }
        TestCase {
            name: "IdleMenu"
            when: false
            function test_confirmation_icons_and_cancel() {
                menu.requestConfirmation("logout", "Log out of Seq Desktop?")
                compare(menu.confirmLabel, "Log out")
                verify(menu.confirmIcon.length > 0)
                const cancel = findChild(menu, "session-cancel")
                const confirm = findChild(menu, "session-confirm")
                verify(cancel !== null && confirm !== null)
                verify(cancel.icon.length > 0 && confirm.icon.length > 0)
                cancel.clicked()
                verify(!menu.confirming)
            }
            function test_no_automatic_apply_or_password_bypass() {
                compare(backend.calls, 0)
                const apply = findChild(editor, "idle-apply")
                verify(!apply.enabled)
                editor.lockBeforeSleep = false
                editor.dirty = true
                verify(!apply.enabled)
                editor.unlockedSleepAccepted = true
                verify(apply.enabled)
                editor.resetDraft()
                compare(backend.calls, 0)
                compare(editor.lockMinutes, 5)
            }
            function test_unsupported_action_is_not_launched() {
                actions.run("not-an-action")
                verify(!actions.busy)
                compare(actions.error, "Unsupported session action")
            }
            function cleanupTestCase() {
                console.log("PASS: idle settings and session confirmation UI")
                Qt.quit()
            }
        }
        Timer {
            interval: 300
            running: true
            onTriggered: {
                // Quickshell is not a qmltestrunner; call assertions explicitly.
                const test = window.contentItem.children.find(function(item) { return item.name === "IdleMenu" })
                test.test_confirmation_icons_and_cancel()
                test.test_no_automatic_apply_or_password_bypass()
                test.test_unsupported_action_is_not_launched()
                test.cleanupTestCase()
            }
        }
    }
}
