import QtQuick
import QtQuick.Window
import QtTest
import "../sddm/seqlinux" as SeqTheme

Item {
    width: 1366
    height: 768
    ListModel {
        id: usersFixture
        property string lastUser: "seqtest"
        ListElement { name: "alice" }
        ListElement { name: "seqtest" }
    }
    ListModel {
        id: sessionsFixture
        property int lastIndex: 1
        ListElement { name: "Seq Desktop" }
        ListElement { name: "Plasma (Wayland)" }
    }
    QtObject {
        id: keyboardFixture
        property bool capsLock: false
        property var layouts: [{shortName: "us"}, {shortName: "ru"}]
        property int currentLayout: 0
    }
    QtObject {
        id: greeterFixture
        property bool canSuspend: true
        property string requestedUser: ""
        property int requestedSession: -1
        property bool passwordMatched: false
        signal loginFailed()
        signal loginSucceeded()
        function login(user, password, session) {
            requestedUser = user
            requestedSession = session
            passwordMatched = password === "fixture"
        }
        function suspend() {}
        function reboot() {}
        function powerOff() {}
    }
    Window {
        id: surface
        width: 1366
        height: 768
        visible: true
        SeqTheme.Main {
            id: view
            anchors.fill: parent
            users: usersFixture
            sessions: sessionsFixture
            greeter: greeterFixture
            layoutBackend: keyboardFixture
            themeConfig: ({background: Qt.resolvedUrl("../assets/wallpaper.png").toString(),
                           logo: Qt.resolvedUrl("../assets/logo.svg").toString(), releaseLabel: "SeqLinux 0.1.0"})
        }
    }
    TestCase {
        name: "SeqGreeter"
        when: windowShown
        function item(name) {
            const result = findChild(view, name)
            verify(result !== null, name)
            return result
        }
        function initTestCase() {
            failOnWarning(/.*ReferenceError.*/)
            failOnWarning(/.*Unable to assign.*/)
            failOnWarning(/.*Binding loop.*/)
            surface.requestActivate()
            wait(150)
        }
        function init() {
            view.busy = false
            view.manualUser = false
            view.errorMessage = ""
            item("password").text = ""
            item("session").currentIndex = sessionsFixture.lastIndex
            view.selectLastUser()
            keyboardFixture.capsLock = false
            greeterFixture.requestedUser = ""
            greeterFixture.passwordMatched = false
        }
        function test_01_remembered_user_and_session_reach_sddm() {
            compare(view.username, "seqtest")
            compare(item("session").currentIndex, 1)
            item("password").text = "fixture"
            mouseClick(item("signIn"))
            compare(greeterFixture.requestedUser, "seqtest")
            compare(greeterFixture.requestedSession, 1)
            verify(greeterFixture.passwordMatched)
            verify(view.busy)
        }
        function test_02_failure_clears_password_and_allows_retry() {
            item("password").text = "fixture"
            view.signIn()
            greeterFixture.loginFailed()
            verify(!view.busy)
            compare(item("password").text, "")
            verify(item("loginError").visible)
            verify(item("signIn").enabled)
        }
        function test_03_manual_username_and_enter() {
            mouseClick(item("otherAccount"))
            item("username").text = "other-user"
            item("password").text = "fixture"
            item("password").forceActiveFocus()
            keyClick(Qt.Key_Return)
            compare(greeterFixture.requestedUser, "other-user")
            verify(greeterFixture.passwordMatched)
        }
        function test_04_layouts_fit_and_render() {
            const sizes = [[1366, 768], [1024, 768], [800, 700], [1920, 1080]]
            for (const size of sizes) {
                surface.width = size[0]
                surface.height = size[1]
                wait(100)
                const card = item("loginCard")
                verify(card.x >= 0)
                verify(card.y >= 0)
                verify(card.x + card.width <= surface.width)
                verify(card.y + card.height <= surface.height - 55)
                const rendered = grabImage(view)
                verify(rendered.width > 0)
                rendered.save("/tmp/seq-greeter-qa/greeter-" + size[0] + ".png")
            }
        }
        function test_05_error_and_caps_lock_fit() {
            surface.width = 1024
            surface.height = 768
            keyboardFixture.capsLock = true
            view.errorMessage = "Sign-in failed. Check your username and password."
            wait(100)
            const card = item("loginCard")
            verify(card.y >= 0)
            verify(card.y + card.height < surface.height - 50)
            const rendered = grabImage(view)
            verify(rendered.width > 0)
            rendered.save("/tmp/seq-greeter-qa/greeter-error.png")
        }
        function test_06_session_popup_keyboard_selection() {
            const selector = item("session")
            selector.forceActiveFocus()
            keyClick(Qt.Key_Space)
            tryCompare(selector.popup, "visible", true)
            keyClick(Qt.Key_Up)
            keyClick(Qt.Key_Return)
            compare(selector.currentIndex, 0)
            tryCompare(selector.popup, "visible", false)
            item("password").text = "fixture"
            view.signIn()
            compare(greeterFixture.requestedSession, 0)
        }
    }
}
