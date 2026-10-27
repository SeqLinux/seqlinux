# Seq Lock

An independent Quickshell configuration, installed as `quickshell/seq-lock`.
It uses real `WlSessionLock` surfaces on every output, not an overlay pretending
to lock the desktop. Restarting SeqShell does not stop its locker process.

`services/Authentication.qml` owns one PAM conversation for all surfaces. It uses
the system-owned `login` policy with the current UID, matching the previous
Hyprlock include chain. Only `PamResult.Success` can unlock. Passwords are never
passed through IPC, commands, logs or preferences; input fields clear on submit,
failure and authentication restart. Esc clears input, never unlocks. The keyboard
layout label is clickable. System PAM prompts may request additional responses.

`components/LockView.qml` presents opaque coverage, optional blurred wallpapers,
clock/date/user/layout controls and a masked input. Missing images fall back to an
opaque solid color. `config/LockPreferences.qml` reads the shared shell style and
lock appearance settings. Changes apply on the next invocation. Automatic QML
reload is disabled while the locker runs.

The panel starts `~/.local/bin/seq-lock`. The helper waits for compositor-confirmed
secure coverage and only falls back to the installed Hyprlock if startup fails.
It never kills a real locker, clears a crashed lock or unlocks through IPC.
Hyprlock's package and config are retained for recovery, not used normally.

`seq-lock preview` is visibly marked NOT LOCKED and never starts PAM or creates a
lock surface. Its close operation cannot close/unlock a real lock. Status IPC
exposes only the preview/locked/secure booleans. There is no credential or unlock
endpoint. Preview can be opened from Settings → Lock screen.

Integration updates Super+L, the panel/menu, the retained legacy power menu and
Hypridle. Idle remains 5 minutes to lock, 10 minutes to power down displays.
Before-sleep now waits for Seq Lock readiness. DPMS uses the installed Lua API.
Actual suspend/resume hardware behavior is not simulated by tests.

Verification includes a real user-entered PAM success on the laptop, a native
PAM-deny fixture, and a nested Hyprland session with two virtual outputs. Killing
the nested test locker left Hyprland's crash-lock screen, not the desktop. No
crashed-lock clearing command was executed. Physical multi-display suspend/resume
testing remains desirable before ISO release.

References: [Quickshell session lock](https://quickshell.org/docs/v0.3.2/types/Quickshell.Wayland/WlSessionLock/),
[PAM context](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Pam/PamContext/).
