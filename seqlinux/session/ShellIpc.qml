import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// External command interface. No visual components or system polling live here.
Scope {
    id: root
    required property var compositor
    required property var keyboardService
    required property var networkService
    required property var metricsService
    required property var systemService
    required property var deviceMenu
    required property var settingsPanel
    required property var notificationAppearance
    required property var brightnessService
    required property var launcher
    required property var seqMenu
    required property var controlCenter
    required property var osdController
    required property var calendar
    required property var trayService
    required property var desktopServices
    required property var lockService
    required property var bluetoothService
    IpcHandler {
        target: "displays"
        function identify(): void {
            root.settingsPanel.displayIdentifyRequested()
        }
    }
    IpcHandler {
        target: "bluetooth"
        function open(): void {
            root.deviceMenu.show(root.compositor.focusedScreen(), "bluetooth")
        }
        function scan(): void {
            if (root.bluetoothService.adapter)
                root.bluetoothService.request("scan", {
                                                  path: root.bluetoothService.adapter.path
                                              })
        }
        function stopScan(): void {
            root.bluetoothService.stopScanning()
        }
        function status(): string {
            return JSON.stringify({
                                      ready: root.bluetoothService.ready,
                                      agentReady: root.bluetoothService.agentReady,
                                      adapters: root.bluetoothService.adapters,
                                      devices: root.bluetoothService.visibleDevices,
                                      pairing: !!root.bluetoothService.prompt,
                                      status: root.bluetoothService.status,
                                      failed: root.bluetoothService.failed
                                  })
        }
    }

    IpcHandler {
        target: "super"
        function tap(): void {
            const screen = root.compositor.focusedScreen()
            switch (Preferences.superTapAction) {
            case "launcher":
                root.launcher.toggle(screen)
                break
            case "menu":
                root.seqMenu.toggle(screen)
                break
            case "controlcenter":
                root.controlCenter.toggle(screen)
                break
            case "settings":
                root.settingsPanel.show(screen, "appearance")
                break
                // none intentionally has no action and no Hyprland tap binding.
            }
        }
    }
    IpcHandler {
        target: "lockscreen"
        function lock(): void {
            root.lockService.start(false)
        }
        function preview(): void {
            root.lockService.start(true)
        }
    }

    IpcHandler {
        target: "keyboard"
        function status(): string {
            return JSON.stringify({
                                      layouts: root.keyboardService.currentLayouts,
                                      options: root.keyboardService.currentOptions,
                                      active: root.keyboardService.activeCode,
                                      catalog: root.keyboardService.layouts.length,
                                      status: root.keyboardService.status
                                  })
        }
        function apply(layouts: string, shortcut: string): void {
            root.keyboardService.apply(layouts, shortcut)
        }
        function next(): void {
            root.keyboardService.next()
        }
    }

    IpcHandler {
        target: "devices"
        function sound(): void {
            root.deviceMenu.show(root.compositor.focusedScreen(), "sound")
        }
        function network(): void {
            root.deviceMenu.show(root.compositor.focusedScreen(), "network")
        }
        function close(): void {
            root.deviceMenu.close()
        }
        function profile(uuid: string): void {
            var profile = root.networkService.profileService.profiles.find(function (item) {
                return item.uuid === uuid
            })
            if (profile)
                root.networkService.profileService.select(profile)
        }
        function status(): string {
            return JSON.stringify({
                                      outputs: root.systemService.outputs.length,
                                      inputs: root.systemService.inputs.length,
                                      streams: root.systemService.audioStreams.length,
                                      connectivity: root.networkService.connectivity,
                                      wifi: root.networkService.networks.length,
                                      profiles: root.networkService.profileService.profiles.length,
                                      profile: root.networkService.profileService.selectedName,
                                      method: root.networkService.profileService.method,
                                      cpu: root.metricsService.cpuPercent,
                                      memory: root.metricsService.memoryPercent
                                  })
        }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void {
            if (root.settingsPanel.presented)
                root.settingsPanel.close()
            else
                root.settingsPanel.show(root.compositor.focusedScreen(), "appearance")
        }
        function page(section: string): void {
            root.settingsPanel.show(root.compositor.focusedScreen(), section)
        }
        function close(): void {
            root.settingsPanel.close()
        }
        function applyNotifications(): void {
            root.notificationAppearance.apply()
        }
        function pin(desktopId: string): string {
            var apps = JSON.parse(Preferences.pinnedApps)
            if (apps.indexOf(desktopId) < 0)
                apps.push(desktopId)
            return root.settingsPanel.update("pinnedApps", JSON.stringify(apps)) ? "Saved" :
                                                                                   "Invalid application"
        }
        function get(key: string): string {
            return Object.prototype.hasOwnProperty.call(Preferences.defaults(), key) ? String(
                                                                                           Preferences[key]) :
                                                                                       "Unknown preference"
        }
        function set(key: string, value: string): string {
            var defaults = Preferences.defaults()
            if (!Object.prototype.hasOwnProperty.call(defaults, key))
                return "Unknown preference"
            var parsed = typeof defaults[key] === "boolean" ? (value === "true" ? true : value === "false"
                                                                                  ? false : null) :
                                                              typeof defaults[key] === "number" ? Number(
                                                                                                      value) : value
            return root.settingsPanel.update(key, parsed) ? "Saved" : "Invalid preference value"
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.launcher.toggle(root.compositor.focusedScreen())
        }
        function show(): void {
            root.launcher.show(root.compositor.focusedScreen())
        }
        function close(): void {
            root.launcher.close()
        }
        function search(query: string): void {
            root.launcher.show(root.compositor.focusedScreen())
            root.launcher.setQuery(query)
        }
        function entries(query: string): string {
            return JSON.stringify(DesktopEntries.applications.values.filter(function (entry) {
                return entry.name.toLowerCase().indexOf(query.toLowerCase()) >= 0
            }).slice(0, 12).map(function (entry) {
                return {
                    id: entry.id,
                    name: entry.name
                }
            }))
        }
    }

    IpcHandler {
        target: "menu"
        function toggle(): void {
            root.seqMenu.toggle(root.compositor.focusedScreen())
        }
    }

    IpcHandler {
        target: "controlcenter"
        function toggle(): void {
            root.controlCenter.toggle(root.compositor.focusedScreen())
        }
        function close(): void {
            root.controlCenter.close()
        }
    }

    IpcHandler {
        target: "osd"
        function brightnessUp(): void {
            root.brightnessService.adjust(0.05)
        }
        function brightnessDown(): void {
            root.brightnessService.adjust(-0.05)
        }
        function volume(): void {
            root.osdController.showVolume(root.systemService.volume, root.systemService.muted,
                                          root.compositor.focusedScreen())
        }
        function showBrightness(): void {
            root.osdController.showBrightness(root.brightnessService.value, root.compositor.focusedScreen())
        }
    }

    // Small, explicit IPC endpoints also support smoke tests without UI automation.
    IpcHandler {
        target: "calendar"
        function toggle(): void {
            root.calendar.toggle(root.compositor.focusedScreen())
        }
        function close(): void {
            root.calendar.close()
        }
        function month(offset: int): void {
            root.calendar.moveMonth(offset)
        }
        function status(): string {
            return JSON.stringify({
                                      month: root.calendar.month.getMonth() + 1,
                                      year: root.calendar.month.getFullYear(),
                                      cells: root.calendar.days.length,
                                      daysInMonth: root.calendar.days.filter(function (day) {
                                          return day.inMonth
                                      }).length,
                                      first: root.calendar.days[0].key,
                                      weeks: root.calendar.weeks
                                  })
        }
    }

    IpcHandler {
        target: "tray"
        function items(): string {
            return JSON.stringify(root.trayService.items.map(function (item) {
                return {
                    key: root.trayService.keyFor(item),
                    title: root.trayService.labelFor(item),
                    hidden: root.trayService.isHidden(item)
                }
            }))
        }
        function hide(key: string): void {
            root.trayService.setHidden(key, true)
        }
        function restore(key: string): void {
            root.trayService.setHidden(key, false)
        }
        function restoreAll(): void {
            root.trayService.restoreAll()
        }
    }
    IpcHandler {
        target: "seqconf"
        function chooseWallpaper(): void {
            root.settingsPanel.show(root.compositor.focusedScreen(), "wallpapers")
            Qt.callLater(function () {
                root.settingsPanel.chooseWallpaper()
            })
        }
        function refresh(feature: string): void {
            const service = root.desktopServices.forSection(feature)
            if (service)
                service.refresh()
        }
        function data(feature: string): string {
            const service = root.desktopServices.forSection(feature)
            return service ? JSON.stringify({
                                                data: service.data,
                                                status: service.status,
                                                failed: service.failed,
                                                busy: service.busy
                                            }) : "Unknown feature"
        }
    }
}
