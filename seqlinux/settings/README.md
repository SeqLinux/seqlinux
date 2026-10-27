# SeqShell preferences

Open from Seq Menu or the Control Center header. These are shell preferences,
not a frontend to System Settings. Changes update QML bindings immediately and
persist in `$XDG_CONFIG_HOME/seqlinux/seqshell.ini` (or `~/.config` when unset).
The English-only screen has twenty-one sections: About, Wallpaper, Lighting,
Displays, Users, Bluetooth, Shortcuts, Lock screen, Disks, appearance, panel/clock, module editor,
tray visibility, calendar, keyboard, sound, Internet/Wi-Fi, IP/DNS profiles,
applications, OSD and notifications. Navigation scrolls independently.
Keyboard layouts and switching shortcuts are independent of the interface language.
Layouts are read from the installed XKB catalogue, applied through the existing
Hyprland Lua API, and restored after startup/config reload only after the user
chooses Apply. No compositor configuration file is rewritten.

The module editor offers thirteen reorderable indicators/actions and up to six
pinned desktop applications. CPU/RAM use `/proc` reads only when enabled; hardware
modules disappear if the device is unavailable. Colors include sixteen presets,
arbitrary RGB hex accents, and six dark backgrounds.

Sound uses native PipeWire APIs for default outputs/inputs, volume, mute and a
per-application mixer. Wi-Fi scanning and personal-network authentication use
native Quickshell/NetworkManager APIs; passwords are never logged or stored in
shell preferences. New enterprise authentication, IPv6, VPN and proxy editors are
not implemented yet. Saved enterprise profiles can be connected.
IP/DNS edits use validated nmcli argument arrays on demand. Save changes the
profile, not the active connection; reconnect is a separate confirmed action.

`config/Preferences.qml` owns defaults and persistence; `config/SettingsSchema.qml`
owns section/module definitions; `SettingRow.qml` owns reusable controls;
`SettingsPanel.qml` assembles pages; `services/SettingsController.qml` validates
changes and coordinates debounced appearance updates. Native backends stay
in `services/` and are shared with compact sound/network menus.
Reset needs a second click and restores shell preferences only.

Bluetooth has a custom device browser shared by Settings and the panel popup.
It supports multiple adapters, power, bounded discovery, pair/connect/disconnect,
explicit forget confirmation, trust and unblocking. `BluetoothService.qml` owns a
single persistent `backend/bluetooth_bridge.py` process using Gio/BlueZ signals,
not polling or interactive bluetoothctl subprocesses. Its per-application Agent1
handles PIN/passkey input and explicit confirmation in `BluetoothPairing.qml`.
It never takes over the default agent, auto-accepts authorization or persists
pairing codes. Closing the browser stops only our discovery reference; existing
connections and other Bluetooth clients are left alone. Discovery also expires
after 45 seconds. Real device pairing still requires a hardware acceptance test.

The seven desktop pages use injected `DesktopFeatureService` adapters and small
Python modules in `backend/`. They run only on opening or explicit actions;
keyboard lighting reads sysfs only while its page is visible. ThinkPad Fn+Space
remains a firmware shortcut; power/mute indicator LEDs are never touched.
ThinkPad keyboard controls require DMI vendor Lenovo/IBM plus a ThinkPad product
name/version/family and actual supported LED devices. Other models or unreadable
DMI hide these controls and reject backend writes. Screen brightness remains
independent. Shell metadata stays in About; the separate SeqConf tab was removed.

`config/seqconf.json` declares the shell development version and project metadata.
Optional `$XDG_CONFIG_HOME/seqlinux/seqconf.json` overrides these fields, never the
actual `/etc/os-release` information. Explicit wallpaper/display selections and
original shortcuts persist atomically in `seqconf-state.json` in the same directory.
Reset preferences does not reset wallpaper, monitors, account data or keybinds.

Displays stages a whole-layout draft: drag monitor tiles with edge snapping or
use Left/Right/Above/Below relative to another output. Identify briefly numbers
physical screens. Resolution, refresh rate, valid scale choices and orientation
are separate controls; manual X/Y is under Advanced. Edits do not affect Hyprland
until Preview changes. Keep or Revert within 20 seconds. A detached watchdog
restores the entire previous layout even if Quickshell closes, including outputs
whose automatic placement would otherwise move. Only connected outputs are
restored; the last active output cannot be disabled. Whole-layout transactions
and watchdog rollback have been tested in nested Hyprland with virtual outputs;
real multi-monitor hotplug verification is still needed.

Shortcuts exposes static `hl.bind` entries from the existing modular Hyprland Lua
file. Select an action, enter a chord and Apply. Actions/comments/line endings are
preserved, runtime conflicts rejected and the original chord can be restored.
Workspace loops, mouse gestures and release bindings are read-only in the static
chord editor. The dedicated Super tap selector controls the plain left-Super
action and can remove that binding entirely. It applies live and after reload;
window/workspace combinations and Super+R are left alone.

Lock screen controls wallpaper/solid/custom backgrounds, blur, dimming, clock size
and clock/date/username/layout visibility. The independent Seq Lock always uses
real session locking and system PAM: these appearance controls cannot bypass
authentication. Preview is marked NOT LOCKED and disables password input.

Users lists AccountsService profiles and edits display names. Account creation,
passwords and roles open the installed graphical `systemsettings kcm_users` editor.
Storage lists devices, filesystem usage and mount points with non-destructive
UDisks mount/unmount controls. Authorizing actions temporarily release the overlay
so the existing polkit password dialog is usable. External editor diagnostics are
saved in `external-editors.log`; no credentials are passed through SeqShell.

Dependencies for these pages: Python 3, python-gobject, BlueZ, AccountsService, UDisks2,
brightnessctl, awww, Hyprland's Lua API, luac, a graphical polkit agent and the
installed KDE account editor. Unavailable features report their actual errors.
For isolated backend tests use `SEQSHELL_SEQCONF_STATE_DIR` in addition to the
temporary settings INI. Do not use tests to alter accounts or system mounts.

IPC examples:

```sh
qs -c seqlinux ipc call settings toggle
qs -c seqlinux ipc call settings page notifications
qs -c seqlinux ipc call settings get clockSeconds
qs -c seqlinux ipc call settings set clockSeconds true
qs -c seqlinux ipc call settings page displays
qs -c seqlinux ipc call displays identify
qs -c seqlinux ipc call settings page bluetooth
qs -c seqlinux ipc call bluetooth open
qs -c seqlinux ipc call bluetooth status
qs -c seqlinux ipc call seqconf refresh about
qs -c seqlinux ipc call seqconf data about
```

`NotificationAppearance.qml` merges notification preferences into the existing
SwayNC JSON config and generates CSS from `notifications/style.css`. Writes are
atomic, debounced, and checked before reloading the daemon. Existing unrelated
config keys are preserved. Notification actions, history, dismissal, clear all,
and DND remain implemented by SwayNC during the transition.

For isolated persistence tests set `SEQSHELL_SETTINGS_PATH` to a temporary file.

`System tray` lists running tray applications with individual visibility switches.
Hidden apps are not closed and remain restorable after disconnecting. `Restore all`
clears only the visibility filter. Right-click visible tray icons for native menus.

Click the panel clock to open the calendar. Its settings choose Monday/Sunday and
optional ISO week numbers. Calendar browsing does not modify the system clock or
store events. See `CONTRIBUTING.md` for extension points and verification guidance.
