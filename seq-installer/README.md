# Seq Installer — preview and UEFI installer

Standalone safe Qt Quick preview based on the user's dark navy / violet SeqLinux
installer concept. **The `preview` launcher remains a simulation.** A separate
native host, ISO-only archinstall worker and direct-to-installer ISO are now under
development in `native/`, `engine/` and the sibling `distribution/` directory.
See `distribution/README.md` for that explicitly separated execution boundary.
Calamares is not installed or executed by either launcher.

## Run

From any directory, run the `preview` launcher alongside this README as a normal
user (without sudo). It resolves its own path; there are no username-specific
paths, shell imports or runtime dependencies on the installed SeqShell config.
It uses the installed Qt 6 `qml` runtime and Basic Qt Quick Controls style.

The window can be resized down to 880×620; long pages scroll without hiding the
navigation footer. A tiling compositor may tile it like another application;
use its normal floating-window action when reviewing the design.

## Scope and guarantees

- Eleven steps: welcome, language, location, keyboard, installation type, disk,
  desktop, user, summary, simulated progress and completion.
- Six installer interface languages: English, Russian, German, French, Spanish
  and Estonian, with a searchable native-name picker. The intended installed
  system locale is independently fixed to **English (`en_US.UTF-8`)** and shown
  separately in the review. This preview does not change the laptop's locale.
- A shipped IANA snapshot with 419 geographic timezones (including UTC), city /
  country / ID search and a region filter. Canonical timezone IDs and country
  names remain in English. Aliases are not presented as duplicate locations.
- A shipped XKB snapshot with 99 base keyboard layouts, searchable by description,
  layout code or language code. Primary and secondary layouts are independent of
  interface language. Only the five original layouts have illustrative key
  diagrams; other layouts are selectable and explicitly marked without a diagram.
- No custom username character whitelist / length cap or password strength /
  length policy. A nonblank username, nonempty password and matching confirmation
  are still required; DNS-style computer-name validation is separate. All typed
  summary values are plain text, never interpreted as markup.
- All disk entries are fixed demo fixtures with non-device IDs. There is no
  lsblk, real device discovery, privileged command, partitioning, mount, package
  operation, account creation, reboot, network call or settings persistence.
- The simulated installer medium is protected from selection. Custom partition
  sizes, mount points and bootloader selection can be previewed without writes.
  Existing-partition editing, dual boot and encryption are not implemented.
- Enter only a made-up password. Password fields exist only in the user-page
  memory, are not copied to model/summary/logs, and clear at finish/reset. Test
  keyboard input also clears. No real authentication is attempted.
- The last page explicitly says nothing was installed and does not offer a real
  reboot. The install action is named **Simulate installation**.
- No Hyprland, SeqShell, SDDM, ArchISO profile or installed desktop config is
  modified by launching or closing this app. The boot menu in the concept is
  reserved for a later boot-image phase, not simulated as a real boot operation.

## Extension boundaries

- `Main.qml`: window, navigation, layout and composition only.
- `theme/InstallerTheme.qml`: shared colors/fonts. Its unique name deliberately
  avoids Qt Quick's built-in `Palette` type.
- `models/InstallerState.qml`: choices, validation, navigation and
  safe summary data; no disk operations or credential storage.
- `models/CatalogSearch.js`: shared pure search normalization and matching.
- `models/PartitionPlan.js`: read-only layout preview; the privileged worker
  independently validates the plan instead of trusting these computed positions.
- `components/PartitionEditor.qml`: stable ListModel-backed partition editor.
- `data/Translations.js`: installer-only translation dictionary and language list.
  English keys are checked for complete additional-locale coverage in tests.
- `data/TimezoneCatalog.js`, `data/KeyboardCatalog.js`: build-time data snapshots.
  There is no runtime file polling or command execution for these lists.
- `pages/`: one component per installer step.
- `components/`: reusable controls and presentation.
- `components/DiagnosticsDialog.qml`, `native/DiagnosticsBridge.*`: native-only
  read-only job report viewer/export. Preview never creates this privileged bridge.
  `engine/diagnostics.py` reads only two fixed trusted log paths with no-follow
  descriptors, byte/line limits and secret/control-character filtering. The
  ISO-specific helper accepts no arguments and grants no general root command.
- `services/PreviewBackend.qml`: a timer-only demonstration adapter. A real
  installation is never enabled by a flag on the preview launcher.
- `VmMain.qml`, `services/VmBackend.qml`, `native/`: explicitly separate native
  host/adapter that shares the approved UI components, uses real disk data only
  in the supported ISO environment and never runs the entire UI as root. The
  historical VmMain/VmBackend filenames do not restrict supported hardware.
- `engine/`: independent guarded ISO worker using reviewed archinstall 4.5.
  It is not imported or invoked by the plain QML preview launcher.
- `native/NetworkBridge.*`, `network/main.py`: an independent ISO-only, unprivileged
  event-driven libnm service. Passwords pass via stdin, never command arguments.
  Volatile live profiles may use /run tmpfs and are never copied to the target.
- `network/validation.py`: pure action/identifier/password validation and BSSID
  deduplication, tested without constructing a network client on the host.
- `components/NetworkDialog.qml`: native Wi-Fi view, also exercised with mock
  state in Qt tests. The standalone preview does not instantiate a live backend.
- `engine/partitioning.py`: allowlisted filesystem/mount/size validation and MiB
  alignment. No caller-provided start offsets, device paths or disk commands.
- `engine/bootloaders.py`: fixed target-only GRUB registration and regeneration.
  `branding.py` maintains the selected installed bootloader after package updates.
- `assets/`: original SVG landscape and simplified world silhouettes. Desktop
  illustrations are not presented as real installed-system screenshots.

The real installer target is an x86-64 UEFI computer or virtual machine,
automatic or custom EFI/ext4 layout, and systemd-boot or GRUB. Hyprland, KDE
Plasma and GNOME can be installed individually or together. Hyprland offers a
choice of Seq Desktop (with SeqShell) or a minimal profile (with Waybar and
Wofi). When several desktops are installed, choose a session at the sign-in
screen. With no desktops selected, the installed system boots to a text console.
Whole-disk erasure requires an explicit checkbox, with the target model, size and
device path displayed; no typed phrase is needed. Changing choices or refreshing
disks resets consent. SATA, NVMe, virtio and eMMC names, non-boot USB targets and
512/4096-byte sectors are supported. Complete LVM groups contained on that one
disk can be replaced, including unmounted active Ubuntu volumes. Read-only LVM
metadata/UUID checks precede scoped deactivation, then physical identity, mounts,
swap and holders are checked again before archinstall replaces the partitions.
Boot media, mounted/in-use disks, shared/foreign/partial or cross-disk LVM groups,
unverified device-mapper, RAID/ZFS/Btrfs/bcache members remain protected.
Existing partitions can be preserved by the default GPT unallocated-space mode:
it creates a separate SeqLinux EFI/root pair and uses GRUB for Windows chainloading,
including a Windows ESP on another disk. Explicit full-disk erasure modes remain
separate. Existing filesystem resizing/conversion and encryption remain unsupported.
Hardware models still need their
own physical validation; virtual-device tests are not a hardware certification.
`engine/lvm_storage.py` isolates immutable LVM ownership plans from deactivation.
The native bridge uses a fixed, no-argument read-only privileged inspector, not
the UI's source path. Its policy authorization is limited to the active ISO user.
No arbitrary command, target path or LVM name is accepted from the UI.
The separate ISO implementation applies timezone/keyboard only to
its new installation target, never the laptop running this preview.
The real account-creation adapter must validate its own supported names and
report OS constraints before installation. Accepting a name in this mock is
not a claim that an arbitrary name can be created by Linux account tools.

## Catalogue sources

`tools/build_catalogs.py` reads the build host's `/usr/share/zoneinfo/zone.tab`,
`iso3166.tab`, `tzdata.zi` and `/usr/share/X11/xkb/rules/evdev.xml`. It only prints
data to stdout and never edits the host. `--catalog timezones` or
`--catalog keyboards` prints the corresponding QML JS library for a reviewed
snapshot update. Without flags it prints both catalogues as JSON.

Coordinates use IANA's signed degrees/minutes/seconds notation, converted once
at build time. The included timezone version is the local installed snapshot
`2026e-dirty`, not a claim about the latest official tzdata release. XKB has its
own source metadata and is not assigned a tzdata version.

## Verification

```sh
mkdir -p /tmp/seq-installer-qa
QT_QPA_PLATFORM=offscreen QT_QUICK_CONTROLS_STYLE=Basic \
    /usr/lib/qt6/bin/qmltestrunner -input seq-installer/tests
```

Run from the project root. The tests exercise validation, protected media,
confirmation, Back/Next, actual mouse/keyboard input, a complete simulated run,
password clearing, all six languages, live search, keyboard selection, bounded
long-list popups and compact rendering. Screenshots are saved
under `/tmp/seq-installer-qa`. QML formatting uses the parent project's settings.
Run `python3 -B seq-installer/tests/PreviewSafetyTest.py` for static guardrails
against adding external-action or persistence APIs to this preview accidentally.
Run `python3 -B seq-installer/tests/CatalogDataTest.py` for data integrity,
coordinate parsing and translation coverage.
