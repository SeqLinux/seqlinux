# Primary SeqShell panel integration

This integration is used on the current laptop and staged into the installer's
Seq Desktop defaults. Source changes are not automatically deployed to the laptop.

- `hypr/seqlinux/startup.lua`: replaces only the Waybar startup line. Other startup commands remain unchanged.
- `bin/seqshell-session` and sibling `bin/seqshell-session-guard`: install together under `~/.local/bin/` (executables). The guard uses Python 3 and Hyprland's native `hyprctl`.
- `systemd/user/seqshell*.service`: install under `~/.config/systemd/user/`, then reload the user manager.
- The helper imports current Hyprland/Wayland environment variables before starting the service. Do not enable it globally in Plasma sessions.
- `seqshell.service` runs one Quickshell instance, restarts on failure and checks readiness after every start. The fallback is removed only once native shell IPC responds in the same live compositor.
- An unexpected Quickshell exit is a service failure even when Qt returns zero
  after a fatal Wayland disconnect. Explicit systemd stops still stop the cgroup.
- Both units use `ExecCondition` to reject non-Hyprland sessions cleanly, without an automatic retry or OnFailure fallback. Every launch path (including direct `run`, fallback, legacy and readiness) also checks session identity.
- The guard requires an exact Hyprland desktop token, Wayland, a user-owned display socket, matching live Hyprland instance/signature/socket/PID and a successful native monitor query. Desktop-name variables or a socket left over/reused after logout are not sufficient. This prevents a supervised restart reconnecting to Plasma when the shared user manager imports KDE's environment.
- `seqshell-fallback.service` preserves a working panel during failures inside Hyprland only. Neither SeqShell nor its Waybar fallback is started in KDE. `PartOf=graphical-session.target` alone is not a session identity check: that user target can remain active across an SDDM desktop switch.
- `seqshell-session legacy` stops the supervised shell and restores Waybar for the current session. `start` returns to SeqShell. Settings → Panel & clock exposes the temporary recovery action without a terminal.

The original Waybar package, configuration and old startup file are backed up,
not deleted. Permanent rollback restores the backed-up startup file and stops
`seqshell.service`; no SDDM or system-wide service modification is needed.

The packaged SVG is the original SeqLinux mark with unnecessary mask/clip
wrappers removed. `SeqLogo.qml` uses a fixed high-resolution raster request;
binding source size to implicit image dimensions would create a layout loop.

## Lock and plain-Super integration

Install sibling `seq-lock/` as `~/.config/quickshell/seq-lock` and `bin/seq-lock`
as an executable in `~/.local/bin`. Keep this configuration independent of the
panel service: stopping/restarting a panel must not terminate a real session lock.
Do not uninstall the old locker until fallback/recovery and ISO checks pass.

`hypr/seqlinux/super-key.lua` belongs beside the existing keybind module. That
module now loads the managed Super tap preference and invokes Seq Lock for its
existing Super+L chord. Other actions/workspace loops remain unchanged. The
runtime SuperKeyService reapplies only that single tap after preference changes
or config reload; it removes the binding entirely for None.

`hypr/hypridle.conf` preserves the existing timeout policy while routing locks and
before-sleep readiness through Seq Lock. Its DPMS actions use native Lua dispatch.
`legacy/seq-power` preserves the old menu but routes its Lock action to Seq Lock.
No SDDM or Plasma session file is changed.

## Per-client rendering compatibility

Install `bin/seq-render` beside the session/lock helpers, and copy
`render-probe/shell.qml` to `~/.local/share/seqlinux/render-probe/shell.qml`.
The ISO's managed terminal/file-manager bindings invoke this helper; the shell
and locker invoke it independently. Do not export its software-rendering options
globally or into the compositor's startup environment.

Auto uses a real vmwgfx Wayland buffer A/B test before selecting software. A
private compositor-session cache avoids repeated probes. Physical/virtio GPUs
retain the GPU path. Settings > Rendering saves a strict per-user preference in
`~/.config/seqlinux/rendering.json`; restarting SeqShell is explicit. Win+Shift+Q
opens a software terminal regardless of that preference. GPU preference failures
can be recovered with `seq-render set auto` followed by a user-service restart.

Install `fallback-waybar/` under `~/.local/share/seqlinux/fallback-waybar/` for the
styled recovery panel. The helper keeps the pre-existing system Waybar config as
a final fallback on deployments that do not have those assets yet. No package is
removed. See `tests/RenderingTest.py` and `tests/RenderingUiTest.qml` for synthetic
logic and mock UI coverage; these do not substitute for a real vmwgfx A/B test.

## Session boundary verification

Run `python3 -B tests/SessionIsolationTest.py`. It uses temporary Unix sockets and
synthetic compositor replies; no real panel or desktop service is started.
Environments that prohibit binding Unix sockets need the normal host runtime.
Also verify `seqshell-session check` against a disposable nested Hyprland and
against Plasma, then attempt `systemctl --user start seqshell.service` in Plasma:
the result must be inactive with an ExecCondition skip and no fallback process.
Do not log out the user's desktop automatically just to test SDDM switching.

## SDDM session list

`bin/seq-sddm-session-filter` is a one-time administrator-authorized setup, not an
autostart. It installs `sddm/20-seqlinux-sessions.conf` and a dedicated catalogue
containing links to the existing Seq Desktop and Plasma entries. It does not
remove Hyprland, UWSM, package-owned desktop files or the user's old Hyprland
configuration. Package updates therefore do not restore duplicate menu entries.
It backs up existing SDDM configuration under `/var/backups/seqlinux/`, refuses
to overwrite a pre-existing filter and never restarts SDDM. An explicit
`Wayland.SessionDir` in the higher-priority `/etc/sddm.conf` must be resolved
before applying this drop-in. With this host's autologin User unset, its existing
Session hint is inactive and is left untouched.

Rollback: move `/etc/sddm.conf.d/20-seqlinux-sessions.conf` into the backup
directory. That restores SDDM's default catalogue on its next start; retained
session links can remain unused. Do not restart SDDM while a user is logged in.
