import QtQuick
import QtTest
import "../models"
import "../services"
import "../models/CatalogSearch.js" as Search

TestCase {
    name: "InstallerPreviewState"
    PreviewBackend {
        id: runner
    }
    InstallerState {
        id: flow
        backend: runner
    }
    function init() {
        runner.ticker.stop()
        runner.running = false
        flow.language = "en"
        verify(flow.reset())
        // Existing erasure fixtures retain their original explicit mode.
        flow.installationMode = "erase"
        flow.bootloader = "systemd-boot"
    }
    function completeChoices() {
        flow.chooseDisk("demo-nvme")
        flow.username = "alex"
        flow.hostname = "seq-pc"
        flow.passwordLength = 12
        flow.passwordMatches = true
    }
    function test_01_welcome_and_back_boundaries() {
        compare(flow.steps.length, 11)
        compare(flow.step, 0)
        verify(!flow.back())
        verify(flow.next())
        compare(flow.step, 1)
        verify(flow.back())
        compare(flow.step, 0)
        verify(!flow.visit(5))
    }
    function test_02_source_and_unknown_disks_cannot_be_selected() {
        flow.step = 5
        verify(!flow.canNext)
        verify(!flow.chooseDisk("demo-usb"))
        verify(!flow.chooseDisk("/dev/nvme0n1"))
        verify(!flow.chooseDisk("unknown"))
        verify(flow.chooseDisk("demo-nvme"))
        verify(flow.canNext)
    }
    function test_03_account_validation() {
        completeChoices()
        verify(flow.userValid)
        for (let name of ["root", "Alex", "bad name", "-alex", "a/b", "a;reboot", "Алексей", "a".repeat(200),
                          "<b>demo</b>"]) {
            flow.username = name
            verify(flow.userValid, name)
        }
        flow.username = "   "
        verify(!flow.userValid)
        flow.username = "alex"
        flow.passwordLength = 0
        verify(!flow.userValid)
        for (let length of [1, 7, 128, 1000]) {
            flow.passwordLength = length
            verify(flow.userValid)
        }
        flow.passwordMatches = false
        verify(!flow.userValid)
        flow.passwordMatches = true
        flow.hostname = "-bad"
        verify(!flow.userValid)
    }
    function test_04_review_requires_all_valid_choices_and_explicit_confirmation() {
        completeChoices()
        flow.step = 9
        verify(!flow.canNext)
        verify(!flow.next())
        flow.reviewConfirmed = true
        verify(flow.canNext)
        flow.desktop = ["seq", "plasma"]
        verify(!flow.reviewConfirmed)
        flow.reviewConfirmed = true
        flow.chooseDisk("demo-sata")
        verify(!flow.reviewConfirmed)
        flow.installationMode = "manual"
        flow.reviewConfirmed = true
        verify(flow.canNext)
        flow.updatePartition(1, "sizeMiB", 999999)
        verify(!flow.canNext)
    }
    function test_05_no_duplicate_keyboard_layouts() {
        flow.secondaryKeyboard = "ru"
        flow.primaryKeyboard = "ru"
        compare(flow.secondaryKeyboard, "")
    }
    function test_06_summary_does_not_contain_password_fields() {
        completeChoices()
        const serialized = JSON.stringify(flow.summary)
        verify(serialized.indexOf("password") < 0)
        verify(serialized.indexOf("alex") >= 0)
        verify(typeof flow.password === "undefined")
    }
    function test_07_simulation_has_no_navigation_or_reset_while_running() {
        completeChoices()
        flow.step = 9
        flow.reviewConfirmed = true
        verify(flow.next())
        compare(flow.step, 10)
        verify(runner.running)
        verify(!flow.back())
        verify(!flow.visit(1))
        verify(!flow.reset())
        verify(!runner.start())
    }
    function test_08_language_changes_step_titles() {
        const english = flow.steps[0].title
        flow.language = "ru"
        compare(flow.steps[0].title, "Приветствие")
        verify(flow.steps[0].title !== english)
    }
    function test_09_reset_clears_password_validation_without_a_ui() {
        completeChoices()
        verify(flow.reset())
        compare(flow.passwordLength, 0)
        verify(!flow.passwordMatches)
    }
    function test_10_full_catalogs_and_search() {
        verify(flow.timezones.length > 400)
        verify(flow.keyboards.length > 90)
        for (let id of ["Europe/Tallinn", "Etc/UTC", "Pacific/Chatham", "America/Argentina/Buenos_Aires",
                        "Asia/Kathmandu"])
            verify(flow.timezones.some(item => item.id === id), id)
        for (let id of ["us", "ru", "jp", "ee", "ua", "ara"])
            verify(flow.keyboards.some(item => item.id === id), id)
        verify(Search.matches(["America/Argentina/Buenos_Aires"], "buenos aires"))
        verify(Search.matches(["São Paulo"], "sao"))
        verify(!Search.matches(["Europe/Tallinn"], "Tokyo"))
    }
    function test_11_installer_languages_never_change_system_language() {
        compare(flow.languages.length, 6)
        completeChoices()
        for (let language of flow.languages) {
            flow.language = language.id
            compare(flow.systemLanguage, "en")
            compare(flow.systemLocale, "en_US.UTF-8")
            verify(flow.selectionsValid)
            compare(flow.summary[0].value, language.nativeName)
            compare(flow.summary[1].value, "English · en_US.UTF-8")
            verify(flow.steps.every(item => item.title.length > 0))
        }
        flow.language = "unknown"
        verify(!flow.selectionsValid)
    }
    function test_12_preservation_is_default_and_requires_explicit_region() {
        flow.reset()
        compare(flow.installationMode, "preserve")
        compare(flow.bootloader, "grub")
        flow.step = 5
        flow.chooseDisk("demo-nvme")
        verify(!flow.canNext)
        flow.spaceId = "demo-free-space"
        verify(flow.canNext)
        const payload = flow.exportChoices()
        compare(payload.spaceId, "demo-free-space")
        compare(payload.partitions.length, 0)
        compare(flow.partitionPlan.rows[0].startMiB, 10240)
        flow.reviewConfirmed = true
        flow.spaceId = "invalid-space"
        verify(!flow.reviewConfirmed)
        verify(!flow.canNext)
    }
}
