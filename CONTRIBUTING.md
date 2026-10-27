# Extending SeqShell

## Licensing

Original project software is licensed under GPL-3.0-only; see `LICENSE` and
`LICENSE-STATUS.md`. Preserve existing third-party notices and document the
origin and license of imported material. Do not assume that artwork is covered
by the software license. No copyright assignment or commercial relicensing
permission is requested by this contribution guide.

SeqShell uses native Quickshell services where available. Keep Hyprland Lua,
session switching, SDDM and fallback desktop components outside shell UI changes.

## Ownership boundaries

- `shell.qml`: composition root, shared service instances, monitor-specific bars and action routing.
- `services/`: system/backend state, validated commands and persistence coordination. No visual controls.
- `config/Preferences.qml`: per-user settings and reset defaults. No username-specific paths.
- `config/SettingsSchema.qml`: settings sections, reusable field descriptions and panel module registry.
- `services/SettingsController.qml`: common validation for settings UI and IPC; debounced notification appearance updates.
- `session/ShellIpc.qml`: external command interface and observable state for smoke tests. Keep it free of visual elements and polling.
- `components/`: shared presentation controls; emit edits instead of owning system state.
- Feature folders (`bar/`, `calendar/`, `settings/`, etc.): small views with explicit injected dependencies.
- `calendar/CalendarModel.js`: pure date arithmetic, independent of windows and system configuration.
- `settings/DisplayGeometry.js`: pure logical-pixel layout, snapping and scale calculations. `MonitorMap` edits drafts, never monitor rules directly.
- `services/BluetoothService.qml`: one persistent private-pipe BlueZ bridge shared by all Bluetooth views; no per-window discovery processes.
- `backend/bluetooth_bridge.py`: Gio ObjectManager/Properties subscriptions and an application-specific Agent1. Do not request default-agent ownership, log pairing codes, or automatically accept pairing authorization.
- `config/seqconf.json`: declared project/shell metadata, not the host's OS identity.
- `services/DesktopServices.qml`: shared on-demand desktop feature adapters and event-driven restoration.
- `backend/`: one Python module per desktop feature; validated argv/DBus calls, atomic user state and locks. UI code never edits accounts, monitor rules or Lua directly.
- Sibling `seq-lock/`: independent security-sensitive locker. Keep authentication and lock ownership out of the panel. Never introduce unlock IPC, production test-auth switches or timed unlocks.

Use descriptive IDs that differ from injected property names. For example,
`trayService: trayBackend` avoids accidental self-bindings such as
`trayService: trayService` inside a component exposing that property.

## Adding a setting or page

1. Add the preference and its reset value to `Preferences.qml`.
2. Register an ordinary field in `SettingsSchema.qml`; the shared controller and `SettingRow` then provide validation and controls.
3. For an advanced page, create a small view in `settings/`, inject its service explicitly and add the view in `SettingsPanel.qml`.
4. Stage potentially disruptive changes locally. Apply/save/reconnect must be explicit user actions.
5. The sidebar scrolls separately, so new pages do not squeeze existing controls.

For desktop feature pages, inject the shared service from `DesktopServices` and
register its section in `forSection`. Keep the JSON command whitelist in `main.py`
explicit. Never put shell expressions into arguments or grant policy privileges.
Use `common.save_section` for locked atomic persistence. Potentially disruptive
monitor changes require an independent watchdog, not a QML timer alone. Native Qt
file dialogs can end up behind layer-shell overlays: use the embedded ImageBrowser.
External editors must close the shell overlay; polkit workflows must release it
until the action finishes. Diagnostic logs must not contain account/Wi-Fi passwords.

## Adding a panel module

1. Add its visibility preference/default and a module entry with stable ID/key/title/icon in `SettingsSchema.qml`.
2. Include its ID in the default module order for the preferred initial placement. The registry automatically appends new modules missing from existing user orders and skips obsolete/duplicate IDs.
3. Define availability/icon/label in `SystemIndicators.qml` and its click route in `shell.qml`.
4. Put new state in a service, not in every monitor's bar. Missing hardware must hide gracefully.

## Tray visibility

`TrayService` filters presentation only. Do not quit applications to hide an icon.
Use stable SNI IDs; Chromium/Electron generic IDs use the application title instead.
Never persist D-Bus addresses or process IDs. Hidden disconnected entries remain
restorable from settings. Application-supplied IDs/titles are best-effort identity:
if an application changes its identity, the user may need to hide it again.

## Style and verification

- All code comments are in English; explain ownership, invariants and non-obvious decisions.
- Use four spaces and the checked-in `.qmlformat.ini`. Do not sort imports automatically.
- Format QML with `/usr/lib/qt6/bin/qmlformat -i -s .qmlformat.ini <files>`.
- `qmllint` is useful but Quickshell's dynamically registered `PanelWindow` and opaque models produce tooling false positives. Never hide these warnings globally or claim a warning-free lint result.
- Run the pure calendar test with `QT_QPA_PLATFORM=offscreen timeout 30s qml6 tests/CalendarModelTest.qml`.
- Run pure backend safety tests with `python3 -B tests/SeqConfValidationTest.py`.
- Run Bluetooth input/agent/cancellation tests with `python3 -B tests/BluetoothValidationTest.py`; these do not mutate real devices.
- Run display geometry tests with `QT_QPA_PLATFORM=offscreen timeout 30s qml6 tests/DisplayGeometryTest.qml`.
- Stage `DisplayDraftUiTest.qml` or `BluetoothPairingUiTest.qml` as `shell.qml` beside a copy of `seqlinux/` in a temporary directory, using an isolated settings INI. The former uses an offscreen QtTest window; the latter shows a simulated confirmation without BlueZ device operations.
- Run `DisplayTransactionIntegration.py` only in an isolated nested compositor, with two `seq-layout*` virtual outputs and its guarded instance/state environment. Never point monitor mutation tests at the user's main compositor.
- Run startup-Super tests with `python3 -B tests/SuperKeyTest.py`. Native PAM rejection fixture: `qs -p tests/lock-pam-deny`; it uses deny-only test policy, never real password guessing.
- Run `python3 -B tests/SessionIsolationTest.py` in a runtime allowing temporary Unix sockets. Keep both panel units and every helper launch path guarded; a shared graphical-session target or desktop-name string alone does not identify a live Hyprland session. Never import a test compositor's environment into the user's systemd manager.
- Test session-lock crashes only in an isolated nested compositor. Real PAM success requires the user entering their own password on the laptop, not revealing it in chat or automation.
- Isolate desktop backend state with `SEQSHELL_SEQCONF_STATE_DIR`. Real account changes, disk formatting and system unmounts are not acceptable smoke tests.
- Test shell changes in a separate instance using `SEQSHELL_SETTINGS_PATH` pointing to a temporary INI, inspect logs and open each changed surface.
- Note that changing notification appearance still updates the shared SwayNC config even with an isolated preference file. Restore/apply the real preferences after such tests.
- Before editing the installed shell, back it up. After changing imported components, perform a clean restart: hot reload does not always invalidate every nested QML import.
- Do not disable old autostarts until replacement tests, rollback and fresh-user ISO checks pass.
