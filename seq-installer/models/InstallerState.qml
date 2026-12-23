import QtQml
import QtQml.Models
import "../data/TimezoneCatalog.js" as Zones
import "../data/KeyboardCatalog.js" as Layouts
import "../data/Translations.js" as I18n
import "PartitionPlan.js" as PartitionPlan

// Shared choice model. The preview cannot elevate; the real worker independently
// validates every exported choice and resolves disk IDs to inspected devices.
QtObject {
    id: root
    required property var backend
    readonly property bool isPreview: backend.preview !== false
    property int step: 0
    property string language: "en"
    readonly property string systemLanguage: "en"
    readonly property string systemLocale: "en_US.UTF-8"
    property string timezone: "Europe/Tallinn"
    property string primaryKeyboard: "us"
    property string secondaryKeyboard: ""
    property string installationMode: "preserve"
    property string spaceId: ""
    readonly property var freeSpaces: selectedDisk ? (selectedDisk.freeSpaces || []) : []
    readonly property var selectedSpace: freeSpaces.find(item => item.id === root.spaceId) || null
    property string bootloader: "grub"
    property int partitionRevision: 0
    property ListModel partitionDraft: ListModel {
        ListElement { mountpoint: "/boot"; filesystem: "fat32"; sizeMiB: 1024 }
        ListElement { mountpoint: "/"; filesystem: "ext4"; sizeMiB: 24576 }
        ListElement { mountpoint: "/home"; filesystem: "ext4"; sizeMiB: 0 }
    }
    readonly property var customPartitions: PartitionPlan.snapshot(partitionDraft, partitionRevision)
    readonly property var partitionPlan: PartitionPlan.build(installationMode, customPartitions,
                                                            selectedDisk ? selectedDisk.size : 0, selectedSpace)
    function updatePartition(index, key, value) {
        if (index < 0 || index >= partitionDraft.count || ["mountpoint", "sizeMiB"].indexOf(key) < 0)
            return
        partitionDraft.setProperty(index, key, value)
        partitionRevision++
        reviewConfirmed = false
    }
    function removePartition(index) {
        if (index < 2 || index >= partitionDraft.count)
            return
        partitionDraft.remove(index)
        partitionRevision++
        reviewConfirmed = false
    }
    function addPartition() {
        const available = ["/home", "/var", "/srv", "/opt"].find(mount =>
            !customPartitions.some(row => row.mountpoint === mount))
        if (!available)
            return
        const last = partitionDraft.count - 1
        if (partitionDraft.get(last).sizeMiB === 0 && last > 1)
            partitionDraft.insert(last, {mountpoint: available, filesystem: "ext4", sizeMiB: 4096})
        else {
            if (partitionDraft.get(last).sizeMiB === 0)
                partitionDraft.setProperty(last, "sizeMiB", 24576)
            partitionDraft.append({mountpoint: available, filesystem: "ext4", sizeMiB: 0})
        }
        partitionRevision++
        reviewConfirmed = false
    }
    property string diskId: ""
    property var desktop: ["seq"]
    readonly property var defaultSoftware: ["firefox", "dolphin"]
    property var software: defaultSoftware
    readonly property var softwareCategories: [
        {title: t("Internet", "Интернет"), apps: [
            {id: "firefox", title: "Firefox"},
            {id: "chromium", title: "Chromium"},
            {id: "thunderbird", title: "Thunderbird"}
        ]},
        {title: t("Office", "Офис"), apps: [
            {id: "libreoffice-still", title: "LibreOffice"},
            {id: "okular", title: "Okular"}
        ]},
        {title: t("Multimedia", "Мультимедиа"), apps: [
            {id: "vlc", title: "VLC"},
            {id: "haruna", title: "Haruna"},
            {id: "obs-studio", title: "OBS Studio"},
            {id: "audacity", title: "Audacity"},
            {id: "kdenlive", title: "Kdenlive"}
        ]},
        {title: t("Graphics", "Графика"), apps: [
            {id: "gimp", title: "GIMP"},
            {id: "krita", title: "Krita"},
            {id: "inkscape", title: "Inkscape"}
        ]},
        {title: t("Chat", "Общение"), apps: [
            {id: "telegram-desktop", title: "Telegram Desktop"},
            {id: "discord", title: "Discord"}
        ]},
        {title: t("Development", "Разработка"), apps: [
            {id: "code", title: "Code OSS"},
            {id: "git", title: "Git"},
            {id: "kate", title: "Kate"}
        ]},
        {title: t("Utilities", "Утилиты"), apps: [
            {id: "dolphin", title: "Dolphin"},
            {id: "ark", title: "Ark"},
            {id: "keepassxc", title: "KeePassXC"},
            {id: "filelight", title: "Filelight"}
        ]}
    ].map(category => ({
        title: category.title,
        apps: category.apps.filter(option => hasDesktop || option.id === "git")
    })).filter(category => category.apps.length > 0)
    readonly property var softwareOptions: softwareCategories.reduce((options, category) => options.concat(category.apps), [])
    readonly property var selectedSoftware: softwareOptions.filter(option => software.includes(option.id))
    onSoftwareChanged: reviewConfirmed = false

    function toggleSoftware(id, checked) {
        software = checked ? [...software.filter(name => name !== id), id] : software.filter(name => name !== id)
    }
    property string hyprlandProfile: "seq"
    readonly property bool hasHyprland: desktop.includes("seq") || desktop.includes("hyprland")
    readonly property bool hasDesktop: desktop.length > 0
    readonly property var desktopProfiles: ["seq", "hyprland", "plasma", "gnome"]

    function toggleDesktop(profile) {
        const updated = desktop.includes(profile) ? desktop.filter(name => name !== profile) : [...desktop, profile]
        desktop = desktopProfiles.filter(name => updated.includes(name))
    }
    function chooseHyprlandProfile(profile) {
        if (hasHyprland)
            desktop = desktop.map(name => name === "seq" || name === "hyprland" ? profile : name)
        hyprlandProfile = profile
    }
    onDesktopChanged: {
        if (desktop.length === 0)
            automaticLogin = false
        reviewConfirmed = false
    }
    property string username: ""
    property string hostname: "seq-pc"
    property bool automaticLogin: false
    property int passwordLength: 0
    property bool passwordMatches: false
    property bool reviewConfirmed: false
    signal clearSecrets

    function t(english, russian) {
        return I18n.translate(language, english, russian)
    }
    readonly property var languages: I18n.languages
    readonly property string languageName: (languages.find(function (item) {
        return item.id === root.language
    }) || languages[0]).nativeName
    readonly property var steps: [
        {
            key: "welcome",
            title: t("Welcome", "Приветствие")
        },
        {
            key: "language",
            title: t("Language", "Язык")
        },
        {
            key: "timezone",
            title: t("Location", "Часовой пояс")
        },
        {
            key: "keyboard",
            title: t("Keyboard", "Клавиатура")
        },
        {
            key: "mode",
            title: t("Installation type", "Тип установки")
        },
        {
            key: "disk",
            title: t("Disk", "Диск")
        },
        {
            key: "desktop",
            title: t("Desktop", "Рабочий стол")
        },
        {
            key: "software",
            title: t("Software", "Программы")
        },
        {
            key: "user",
            title: t("User account", "Пользователь")
        },
        {
            key: "summary",
            title: t("Summary", "Проверка")
        },
        {
            key: "progress",
            title: t("Installation", "Установка")
        },
        {
            key: "finish",
            title: t("Finish", "Завершение")
        }
    ]
    readonly property var timezones: Zones.entries
    readonly property var keyboards: Layouts.entries.map(function (item) {
        const names = {
            us: root.t("English (US)", "Английская (США)"),
            ru: root.t("Russian", "Русская"),
            de: root.t("German", "Немецкая"),
            fr: root.t("French", "Французская"),
            es: root.t("Spanish", "Испанская")
        }
        return {
            id: item.id,
            name: names[item.id] || item.name,
            languages: item.languages
        }
    })
    readonly property var disks: isPreview ? demoDisks : backend.disks
    readonly property var demoDisks: [
        {
            id: "demo-nvme",
            title: "Virtual NVMe",
            detail: "64 GiB · NVMe · DEMO-0001",
            size: 64,
            freeSpaces: [{id: "demo-free-space", startMiB: 10240, sizeMiB: 55295, title: "Unallocated · 54 GiB · DEMO"}],
            source: false
        },
        {
            id: "demo-sata",
            title: "Virtual SATA",
            detail: "128 GiB · SATA · DEMO-0002",
            size: 128,
            source: false
        },
        {
            id: "demo-usb",
            title: "Installer media",
            detail: "8 GiB · USB · DEMO-USB",
            size: 8,
            source: true
        }
    ]
    readonly property var selectedDisk: disks.find(function (item) {
        return item.id === root.diskId
    }) || null
    // Completeness checks only. A real account adapter must report its own OS
    // constraints; this mock must not silently rewrite or execute a typed name.
    readonly property bool usernameValid: username.trim().length > 0
    readonly property bool hostnameValid: /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(hostname)
    readonly property bool userValid: usernameValid && hostnameValid && passwordLength > 0 && passwordMatches
    readonly property bool selectionsValid: languages.some(function (item) {
        return item.id === root.language
    }) && timezones.some(function (item) {
        return item.id === root.timezone
    }) && keyboards.some(function (item) {
        return item.id === root.primaryKeyboard
    }) && (!secondaryKeyboard || (secondaryKeyboard !== primaryKeyboard && keyboards.some(function (item) {
        return item.id === root.secondaryKeyboard
    }))) && ["erase", "manual", "preserve"].indexOf(installationMode) >= 0 && partitionPlan.valid
                                            && ["systemd-boot", "grub"].indexOf(bootloader) >= 0
                                            && (installationMode !== "preserve" || bootloader === "grub")
                                            && selectedDisk !== null
                                            && !selectedDisk.source && selectedDisk.size >= 32
    readonly property bool canNext: {
        if (!isPreview && !backend.ready)
            return false
        if (step >= 10)
            return false
        if (step === 5)
            return selectedDisk !== null && !selectedDisk.source && partitionPlan.valid
        if (step === 8)
            return userValid
        if (step === 9)
            return selectionsValid && userValid && reviewConfirmed
        return true
    }
    readonly property string desktopName: {
        const names = {seq: "Seq Desktop", hyprland: t("Hyprland (Minimal)", "Hyprland (минимальный)"),
                       plasma: "KDE Plasma", gnome: "GNOME"}
        return hasDesktop ? desktop.map(name => names[name]).join(" + ")
                          : t("Console only", "Только консоль")
    }
    readonly property string layoutName: (installationMode === "preserve" && selectedSpace
        ? "Unallocated: " + selectedSpace.title + "\n" : "") + partitionPlan.rows.map(row => row.mountpoint + " · " +
        row.filesystem + " · " + (row.sizeMiB / 1024).toFixed(2) + " GiB").join("\n")
    readonly property var summary: [
        {
            label: t("Installer language", "Язык установщика"),
            value: languageName
        },
        {
            label: t("System language", "Язык системы"),
            value: "English · " + systemLocale
        },
        {
            label: t("Timezone", "Часовой пояс"),
            value: timezone
        },
        {
            label: t("Keyboard", "Клавиатура"),
            value: keyboardName(primaryKeyboard) + (secondaryKeyboard ? " + " + keyboardName(
                                                                            secondaryKeyboard) : "")
        },
        {
            label: t("Target", "Назначение"),
            value: selectedDisk ? selectedDisk.title + " · " + selectedDisk.size + (isPreview ? " GiB (DEMO)" :
                                                                                                " GiB · "
                                                                                                + selectedDisk.path) :
                                  "—"
        },
        {
            label: t("Layout", "Разметка"),
            value: layoutName
        },
        {
            label: t("Bootloader", "Загрузчик"),
            value: bootloader === "grub" ? "GRUB · UEFI" : "systemd-boot · UEFI"
        },
        {
            label: t("Desktop", "Рабочий стол"),
            value: desktopName
        },
        {
            label: t("Additional software", "Дополнительные программы"),
            value: selectedSoftware.map(option => option.title).join(", ") || t("None", "Нет")
        },
        {
            label: t("User", "Пользователь"),
            value: username
        },
        {
            label: t("Computer", "Компьютер"),
            value: hostname
        },
        {
            label: t("Automatic login", "Автоматический вход"),
            value: automaticLogin ? t("Enabled", "Включён") : t("Disabled", "Отключён")
        }
    ]
    function keyboardName(id) {
        const keyboard = keyboards.find(function (item) {
            return item.id === id
        })
        return keyboard ? keyboard.name : "—"
    }
    function exportChoices() {
        return {
            diskId: diskId,
            timezone: timezone,
            primaryKeyboard: primaryKeyboard,
            secondaryKeyboard: secondaryKeyboard,
            desktop: desktop,
            software: selectedSoftware.map(option => option.id),
            bootloader: bootloader,
            installationMode: installationMode,
            partitions: installationMode === "manual" ? customPartitions : [],
            spaceId: installationMode === "preserve" ? spaceId : "",
            username: username,
            hostname: hostname,
            automaticLogin: hasDesktop && automaticLogin,
            confirmed: reviewConfirmed,
            // Bind checkbox consent to the selected, inspected disk without typing.
            eraseDevice: selectedDisk && selectedDisk.path ? selectedDisk.path : ""
        }
    }
    function chooseDisk(id) {
        const disk = disks.find(function (item) {
            return item.id === id
        })
        if (!disk || disk.source)
            return false
        diskId = id
        return true
    }
    function next() {
        if (!canNext)
            return false
        if (step === 9) {
            if (!backend.start())
                return false
            step = 10
        } else
            step++
        return true
    }
    function back() {
        if (step <= 0 || step >= 10 || backend.running)
            return false
        step--
        reviewConfirmed = false
        return true
    }
    function visit(index) {
        if (index < 0 || index >= step || step >= 10 || backend.running)
            return false
        step = index
        reviewConfirmed = false
        return true
    }
    function reset() {
        if (backend.running)
            return false
        forgetSecrets()
        username = ""
        hostname = "seq-pc"
        automaticLogin = false
        primaryKeyboard = "us"
        secondaryKeyboard = ""
        installationMode = "preserve"
        bootloader = "grub"
        partitionDraft.clear()
        partitionDraft.append({mountpoint: "/boot", filesystem: "fat32", sizeMiB: 1024})
        partitionDraft.append({mountpoint: "/", filesystem: "ext4", sizeMiB: 24576})
        partitionDraft.append({mountpoint: "/home", filesystem: "ext4", sizeMiB: 0})
        partitionRevision++
        diskId = ""
        hyprlandProfile = "seq"
        desktop = ["seq"]
        software = defaultSoftware
        reviewConfirmed = false
        step = 0
        backend.reset()
        return true
    }
    function forgetSecrets() {
        passwordLength = 0
        passwordMatches = false
        clearSecrets()
    }
    onPrimaryKeyboardChanged: {
        if (secondaryKeyboard === primaryKeyboard)
            secondaryKeyboard = ""
        reviewConfirmed = false
    }
    onSecondaryKeyboardChanged: reviewConfirmed = false
    onLanguageChanged: reviewConfirmed = false
    onTimezoneChanged: reviewConfirmed = false
    onInstallationModeChanged: {
        reviewConfirmed = false
        spaceId = ""
        if (installationMode === "preserve")
            bootloader = "grub"
    }
    onSpaceIdChanged: reviewConfirmed = false
    onBootloaderChanged: reviewConfirmed = false
    onDiskIdChanged: {
        reviewConfirmed = false
        spaceId = ""
    }
    onSelectedDiskChanged: {
        reviewConfirmed = false
    }
    onUsernameChanged: reviewConfirmed = false
    onHostnameChanged: reviewConfirmed = false
    onAutomaticLoginChanged: reviewConfirmed = false
    onPasswordLengthChanged: reviewConfirmed = false
    onPasswordMatchesChanged: reviewConfirmed = false
    property Connections backendEvents: Connections {
        target: root.backend
        function onFinished() {
            root.step = 11
            root.forgetSecrets()
        }
    }
}
