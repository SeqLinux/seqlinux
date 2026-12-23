import QtQuick
import QtTest
import ".." as Installer

Item {
    width: 1100
    height: 740
    Installer.Main {
        id: app
        width: 1100
        height: 740
        animationsEnabled: false
    }
    TestCase {
        id: tests
        name: "InstallerPreviewUI"
        when: windowShown
        function initTestCase() {
            failOnWarning(/.*ReferenceError.*/)
            failOnWarning(/.*Unable to assign.*/)
            failOnWarning(/.*Binding loop.*/)
            app.requestActivate()
            wait(100)
        }
        function init() {
            app.controller.language = "en"
            app.controller.reset()
            app.controller.installationMode = "erase"
            app.controller.bootloader = "systemd-boot"
            wait(30)
        }
        function item(name) {
            const result = findChild(app.contentItem, name)
            verify(result !== null, name)
            return result
        }
        function next() {
            verify(item("next-button").enabled)
            mouseClick(item("next-button"))
            wait(25)
        }
        function typeInto(name, text) {
            const field = item(name)
            mouseClick(field)
            field.forceActiveFocus()
            for (let character of text)
                keyClick(character)
        }
        function screenshot(name) {
            wait(60)
            grabImage(app.contentItem).save("/tmp/seq-installer-qa/" + name + ".png")
        }
        function test_software_categories_and_optional_defaults() {
            app.controller.step = 7
            wait(50)
            tryCompare(item("software-firefox"), "checked", true)
            mouseClick(item("software-firefox"))
            mouseClick(item("software-category-6"))
            wait(50)
            tryCompare(item("software-dolphin"), "checked", true)
            compare(item("software-filelight").checked, false)
            mouseClick(item("software-dolphin"))
            mouseClick(item("software-filelight"))
            compare(app.controller.selectedSoftware.map(option => option.id), ["filelight"])
            mouseClick(item("software-category-0"))
            tryCompare(item("software-firefox"), "checked", false)
        }
        function test_01_concept_palette_and_all_pages_render() {
            compare(app.color.toString(), "#101715")
            const names = ["welcome", "language", "location", "keyboard", "mode", "disk", "desktop", "software", "user", "summary",
                           "progress", "finish"]
            for (let index = 0; index < names.length; index++) {
                app.controller.step = index
                screenshot(names[index])
                verify(app.width >= 880)
            }
        }
        function test_02_full_click_keyboard_and_preview_flow() {
            next()
            mouseClick(item("language-ru"))
            compare(app.controller.language, "ru")
            mouseClick(item("language-en"))
            next()
            next()
            next()
            next()
            compare(app.controller.step, 5)
            verify(!item("next-button").enabled)
            verify(!item("demo-usb").enabled)
            mouseClick(item("demo-nvme"))
            next()
            mouseClick(item("desktop-plasma"))
            compare(app.controller.desktop, ["seq", "plasma"])
            next()
            next()
            compare(app.controller.step, 8)
            verify(!item("next-button").enabled)
            typeInto("username", "alex")
            typeInto("test-password", "preview42")
            typeInto("confirm-password", "preview42")
            verify(app.controller.userValid)
            screenshot("user-filled")
            next()
            compare(app.controller.step, 9)
            verify(!item("next-button").enabled)
            mouseClick(item("review-confirmation"))
            verify(item("next-button").enabled)
            screenshot("summary-filled")
            next()
            compare(app.controller.step, 10)
            verify(app.previewBackend.running)
            verify(!app.controller.back())
            wait(2300)
            screenshot("progress-running")
            tryCompare(app.controller, "step", 11, 9000)
            compare(app.previewBackend.progress, 100)
            compare(item("test-password").text, "")
            compare(item("confirm-password").text, "")
            screenshot("finish-complete")
            mouseClick(item("reset-preview"))
            compare(app.controller.step, 0)
            compare(item("username").text, "")
        }
        function test_03_russian_and_minimum_size() {
            app.controller.language = "ru"
            app.width = 880
            app.height = 620
            for (let index = 0; index < 10; index++) {
                app.controller.step = index
                screenshot("compact-ru-" + index)
                const button = item("next-button")
                const corner = button.mapToItem(app.contentItem, button.width, button.height)
                verify(corner.x <= app.width && corner.y <= app.height)
                const viewport = item("page-viewport")
                if (viewport.contentHeight > viewport.height) {
                    mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -700)
                    tryVerify(function () {
                        return viewport.contentY > 0
                    }, 1000)
                    screenshot("compact-scrolled-ru-" + index)
                }
            }
            app.width = 1100
            app.height = 740
        }
        function test_04_search_and_keyboard_selection() {
            app.controller.step = 2
            const zones = item("timezone-results")
            compare(zones.count, 419)
            mouseClick(zones)
            tryCompare(zones.popup, "visible", true)
            verify(zones.popup.height <= 280)
            screenshot("timezone-catalog-open")
            keyClick(Qt.Key_Escape)
            const previous = app.controller.timezone
            typeInto("timezone-search", "no-such-city")
            compare(zones.count, 0)
            verify(!zones.enabled)
            compare(app.controller.timezone, previous)
            item("timezone-search").clear()
            typeInto("timezone-search", "Chatham")
            compare(zones.count, 1)
            mouseClick(zones)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            tryCompare(app.controller, "timezone", "Pacific/Chatham")
            screenshot("timezone-search-selected")
            app.controller.step = 3
            typeInto("keyboard-search", "Japanese")
            const layouts = item("primary-keyboard")
            compare(layouts.count, 1)
            compare(app.controller.primaryKeyboard, "us")
            mouseClick(layouts)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            tryCompare(app.controller, "primaryKeyboard", "jp")
            screenshot("keyboard-search-selected")
            item("keyboard-search").clear()
            compare(layouts.count, 99)
        }
        function test_05_short_password_and_literal_summary() {
            app.controller.step = 8
            typeInto("username", "<b>demo</b>")
            typeInto("test-password", "x")
            typeInto("confirm-password", "x")
            verify(app.controller.userValid)
            next()
            const name = item("summary-value-9")
            compare(name.text, "<b>demo</b>")
            compare(name.textFormat, Text.PlainText)
            compare(app.controller.passwordLength, 1)
        }
        function test_06_manual_partition_editor_and_bootloader() {
            app.controller.step = 4
            mouseClick(item("mode-manual"))
            compare(app.controller.installationMode, "manual")
            const loader = item("bootloader-choice")
            mouseClick(loader)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            compare(app.controller.bootloader, "grub")
            screenshot("custom-mode-grub")
            app.controller.step = 5
            app.controller.chooseDisk("demo-nvme")
            verify(app.controller.partitionPlan.valid)
            const size = item("partition-size-1")
            size.forceActiveFocus()
            keyClick(Qt.Key_A, Qt.ControlModifier)
            for (let character of "28672")
                keyClick(character)
            keyClick(Qt.Key_Tab)
            compare(app.controller.customPartitions[1].sizeMiB, 28672)
            verify(app.controller.partitionPlan.valid)
            mouseClick(item("add-partition"))
            compare(app.controller.partitionDraft.count, 4)
            verify(app.controller.partitionPlan.valid)
            screenshot("custom-partitions")
            app.controller.updatePartition(1, "sizeMiB", 999999)
            verify(!app.controller.canNext)
            screenshot("custom-partitions-invalid")
            app.controller.updatePartition(1, "sizeMiB", 28672)
            app.controller.removePartition(2)
            verify(app.controller.partitionPlan.valid)
            compare(app.controller.exportChoices().bootloader, "grub")
            compare(app.controller.exportChoices().partitions.length, 3)
        }
        function test_desktop_profiles_are_independent_and_console_only_is_valid() {
            app.controller.step = 6
            mouseClick(item("desktop-plasma"))
            mouseClick(item("desktop-hyprland"))
            compare(app.controller.desktop, ["plasma"])
            verify(!item("hyprland-profile").visible)
            mouseClick(item("desktop-gnome"))
            compare(app.controller.desktop, ["plasma", "gnome"])
            mouseClick(item("desktop-plasma"))
            compare(app.controller.desktop, ["gnome"])
            mouseClick(item("desktop-hyprland"))
            mouseClick(item("desktop-plasma"))
            compare(app.controller.desktop, ["seq", "plasma", "gnome"])
            const profile = item("hyprland-profile")
            mouseClick(profile)
            keyClick(Qt.Key_End)
            keyClick(Qt.Key_Return)
            tryCompare(profile, "currentIndex", 1)
            compare(app.controller.exportChoices().desktop, ["hyprland", "plasma", "gnome"])
            screenshot("desktop-minimal-plasma-gnome")
            app.controller.automaticLogin = true
            mouseClick(item("desktop-none"))
            compare(app.controller.desktop, [])
            compare(app.controller.desktopName, "Console only")
            verify(app.controller.canNext)
            verify(!app.controller.exportChoices().automaticLogin)
            verify(!app.controller.automaticLogin)
            screenshot("desktop-console-only")
        }
        function test_07_all_installer_languages_at_compact_size() {
            app.width = 880
            app.height = 620
            for (let language of app.controller.languages) {
                app.controller.step = 1
                mouseClick(item("language-" + language.id))
                compare(app.controller.language, language.id)
                compare(app.controller.systemLocale, "en_US.UTF-8")
                screenshot("languages-" + language.id)
                for (let step of [0, 2, 3, 7, 8]) {
                    app.controller.step = step
                    screenshot("compact-" + language.id + "-" + step)
                    const button = item("next-button")
                    const corner = button.mapToItem(app.contentItem, button.width, button.height)
                    verify(corner.x <= app.width && corner.y <= app.height)
                }
            }
            app.width = 1100
            app.height = 740
        }
        function cleanupTestCase() {
            app.close()
        }
    }
}
