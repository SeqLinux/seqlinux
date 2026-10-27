// Adapt compositor monitors and workspaces for shared shell views.
import Quickshell
import Quickshell.Hyprland

Scope {
    readonly property var workspaces: Hyprland.workspaces
    readonly property var focusedWorkspace: Hyprland.focusedWorkspace

    function monitorFor(screen) {
        return Hyprland.monitorFor(screen)
    }

    function focusedScreen() {
        var screens = Quickshell.screens
        var focused = Hyprland.focusedMonitor
        for (var i = 0; i < screens.length; ++i) {
            var monitor = Hyprland.monitorFor(screens[i])
            if (monitor === focused || (monitor && focused && monitor.name === focused.name))
                return screens[i]
        }
        return screens.length > 0 ? screens[0] : null
    }

    function activateWorkspace(workspace) {
        if (workspace)
            workspace.activate()
    }
}
