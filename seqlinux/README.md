# SeqShell

SeqShell is the Quickshell desktop surface for Seq Desktop. The current preview
contains a multi-monitor bar, native Hyprland workspaces, application launcher,
Seq Menu, control center, native MPRIS media controls, system OSD, and a SwayNC
notification compatibility layer. Native compositor and system state live in
separate service modules so UI surfaces share them without duplicate polling.
The English-only custom SeqShell settings window configures appearance, panel,
13 reorderable modules, pinned apps, keyboard languages, sound, Wi-Fi, IPv4/DNS,
launcher, OSD, notifications, tray visibility and calendar. Preferences persist
per user and apply live. Click the centered clock to browse the calendar; hide
individual tray applications in Settings → System tray without closing them.
Bluetooth now has a custom browser in settings and the panel popup, including
pairing-code confirmation. Its shared event-driven BlueZ bridge leaves existing
Bluetooth clients and their default agent intact.
SwayNC popup and history surfaces use the same accent, opacity, font, and corners.
Launcher, menu, control center, and OSD target the focused Hyprland monitor.
The bar collapses secondary indicator labels and hides media when horizontal
space is tight, while the clock remains fixed at the geometric center.

Settings also include About, Wallpaper, Lighting, Displays, Users,
Shortcuts and Disks. About reports actual host information separately from the
packaged development shell version. SeqConf's central manifest is
`config/seqconf.json`; user metadata overrides and explicit system selections
live under `$XDG_CONFIG_HOME/seqlinux`. Wallpaper browsing is embedded in the
shell, with per-output awww controls. Displays supports drag-and-snap arrangement,
relative positioning, screen identification and separate resolution/refresh/scale
selectors. Whole-layout previews use a 20-second independent rollback watchdog.
Account passwords and administrator roles remain in the
installed trusted graphical account editor; no passwordless policy is added.
Static Lua shortcuts are edited individually with validation, backup and rollback.
Disk actions never format or repartition; system mount points are protected.
ThinkPad lighting controls require Lenovo/IBM ThinkPad identification from DMI
and available lighting LEDs. Other machines retain generic screen brightness only.
There is no separate SeqConf page; About retains shell/version information.

Seq Lock is a separate sibling Quickshell configuration with PAM and real Wayland
session-lock surfaces. Lock appearance and preview are in Settings → Lock screen.
Settings → Shortcuts configures the plain left-Super tap: application search,
Seq Menu, Control Center, settings, or no binding. Super+R remains unchanged.
About is only in settings; the desktop-switching menu block is hidden, with its
implementation retained for later use.

SeqShell now runs as the primary panel on this laptop and reserves screen space.
Hyprland starts the user service through the installed session helper:

```sh
~/.local/bin/seqshell-session start
```

Temporary Waybar recovery (also available in Settings → Panel & clock):

```sh
~/.local/bin/seqshell-session legacy
```

Waybar's package/config remain installed as a fallback. Service failures start
the fallback; a successful SeqShell restart removes it after IPC readiness checks.
The service is explicitly started only by Hyprland, not enabled for Plasma.
Its main and fallback units also verify the live compositor before every start:
an automatic restart after logout cannot reconnect to KDE's Wayland socket.
For a separate preview, set `SEQSHELL_PREVIEW=1` and an isolated
`SEQSHELL_SETTINGS_PATH` before launching a separate config path. SwayNC remains
the notification backend. ISO deployment is still a separate verification phase.

All QML uses the repository formatter configuration; code comments are English.
See `CONTRIBUTING.md` for service/UI boundaries, adding settings/modules, IPC,
tray identity rules and the calendar regression test.
