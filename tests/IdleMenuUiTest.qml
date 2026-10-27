// Stage as shell.qml beside seqlinux/. No real session action is executed here.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "seqlinux/settings"
import "seqlinux/menu"
import "seqlinux/services"

ShellRoot {
    QtObject {
        id: backend
        property bool busy: false
        property int calls: 0
        property int refreshes: 0
        property var lastPayload: ({})
        property var data: ({})
        function refresh() {
            refreshes++
            data = {available: true, lockMinutes: 5, displayMinutes: 10, suspendMinutes: 0, lockBeforeSleep: true}
        }
        function perform(action, payload) { calls++; lastPayload = payload; return true }
    }
    SessionActions { id: actions }
    SeqMenu { id: menu }
    PanelWindow {
        id: window
        visible: true
        implicitWidth: 640
        implicitHeight: 780
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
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
                verify(backend.refreshes > 0, "Opening the page must load the backend policy")
                verify(editor.available, "Controls must be enabled after the first load")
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
            function test_timer_presets_and_custom_input() {
                const row = findChild(editor, "idle-lock-timer")
                const preset = findChild(row, "idle-preset")
                const custom = findChild(row, "idle-custom-minutes")
                const save = findChild(editor, "idle-apply")
                verify(row !== null && preset !== null && custom !== null)
                preset.edited("idlePreset", 15)
                compare(editor.lockMinutes, 15)
                verify(save.enabled)
                preset.edited("idlePreset", -1)
                custom.forceActiveFocus()
                custom.selectAll()
                keyClick("4")
                keyClick("2")
                compare(editor.lockMinutes, 42)
                verify(custom.acceptableInput)
                save.clicked()
                compare(backend.calls, 1)
                compare(backend.lastPayload.lockMinutes, 42)
                custom.selectAll()
                keyClick(Qt.Key_Backspace)
                verify(!save.enabled)
                editor.resetDraft()
                compare(custom.text, "5")
                verify(!row.customMode)
                verify(!save.enabled)
                preset.edited("idlePreset", 0)
                compare(editor.lockMinutes, 0)
                verify(save.enabled)
                editor.resetDraft()
            }
            function test_timer_mouse_selection() {
                const row = findChild(editor, "idle-lock-timer")
                const choice = findChild(row, "setting-choice")
                verify(choice !== null)
                mouseClick(choice, choice.width / 2, choice.height / 2)
                tryCompare(choice.popup, "visible", true)
                wait(200)
                const list = choice.popup.contentItem
                const option = list.itemAtIndex(3)
                verify(option !== null)
                mouseClick(option, option.width / 2, option.height / 2)
                tryCompare(editor, "lockMinutes", 10)
                verify(editor.dirty)
                editor.resetDraft()
                const previousRefreshes = backend.refreshes
                editor.visible = false
                editor.visible = true
                verify(backend.refreshes > previousRefreshes)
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
                try {
                    test.test_confirmation_icons_and_cancel()
                    test.test_no_automatic_apply_or_password_bypass()
                    test.test_unsupported_action_is_not_launched()
                    test.test_timer_presets_and_custom_input()
                    test.test_timer_mouse_selection()
                    test.cleanupTestCase()
                } catch (error) {
                    console.error("FAIL: idle settings UI", error)
                    Qt.quit()
                }
            }
        }
    }
}
