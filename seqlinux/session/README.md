# Session

Session actions will reuse SeqLinux's existing SDDM session selection helper.

`ShellIpc.qml` contains explicit IPC endpoints for launcher, menu, settings,
device controls, OSD, keyboard, tray visibility and calendar. The composition
root injects shared backends and windows; IPC never creates a competing UI or
polling loop. Keep public command names compatible with existing Hyprland binds.
