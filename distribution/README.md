# SeqLinux installer ISO — development UEFI build

Package/repository preparation and Proxmox publishing are documented in
[packages/README.ru.md](packages/README.ru.md). Terminal defaults are maintained
under `terminal/` and staged into future installed systems, not the live recovery shell.

This is a separate, direct-to-installer ArchISO build, not a copy of the laptop
or a modification of the old working Live ISO. It boots a dedicated unprivileged
Hyprland kiosk session and opens the native Qt Quick installer immediately.
There is no SDDM, Plasma or SeqShell running in the installer environment.
Version 2026.10.17 uses ArchISO-style console autologin for the unprivileged
`seq-installer` account. TTY1 starts Hyprland; TTY2 provides a recovery shell.
No password is needed for these local live sessions. This replaces the invalid
greetd fallback that previously tried to run a compositor as a greeter.

## Recovery

- Win+Q opens Foot; Win+I opens or focuses the installer; Win+D shows diagnostics.
- Win+N opens NetworkManager's connection editor for Ethernet/Wi-Fi setup.
- The native **Network & Wi-Fi** button opens the installer's own connection
  dialog without a terminal. It stays accessible before installation, including
  when Ethernet is disconnected. Network changes are disabled while installing.
- Alt+Tab switches windows. Ctrl+Alt+F2 opens the recovery console; Ctrl+Alt+F1
  returns to the graphical session.
- `seq-installer` opens the wizard from a graphical terminal.
- `seq-installer-recover` asks Hyprland to reopen it from TTY2. Return with
  Ctrl+Alt+F1, then press Win+I to focus its workspace after the VT switch.
- **Diagnostics** is available throughout the native wizard and opens
  automatically after a failed job. It reads a bounded snapshot of the fixed
  worker/Archinstall logs through a dedicated read-only polkit helper. No sudo,
  live password, arbitrary privileged file path or root shell is needed.
- **Save report** writes the filtered snapshot to the live user's Desktop with
  private permissions. Copy it off the live system before shutting down. The
  original protected logs and Desktop report are temporary; this feature cannot
  recover a previous boot's lost `/run` log. Reports are never uploaded automatically.
- `seq-installer-logs` prints the same report in a terminal (no arguments or sudo).
  It filters credential fields, password hashes, terminal escapes and controls;
  users should still review reports before sharing them.
- `seq-installer-diagnostics` prints UI/compositor logs from
  `~/.local/state/seq-installer/` and then the protected job-log snapshot.
- A UI failure opens a diagnostic terminal. Closing a window no longer shuts
  down the computer; only an explicit shutdown action requests poweroff.

The Qt Quick wizard uses the software renderer over Wayland shared memory; it
does not need working virtual GPU 3D acceleration. Hyprland remains the compositor.

## Live networking and RAM boot

The ISO explicitly sets `copytoram=n`. ArchISO's automatic RAM-copy optimization
otherwise unmounts bootmnt on higher-memory USB boots, invalidating the source
proof used by the installer. Keeping the source mounted preserves the existing
boot-disk exclusion; the check is not bypassed. Include 8 GiB USB image boot in QA.

The network dialog uses a separate unprivileged libnm helper and typed stdin JSON,
not shell commands containing passwords. It scans on demand and receives device,
AP, signal, connectivity and activation changes through NetworkManager signals.
Users can toggle Wi-Fi, select a visible network, submit a masked password,
disconnect and retry after failure. Open, OWE and WPA/WPA2/WPA3 personal networks
are supported; hidden SSIDs, enterprise/WEP setup and captive-portal browser login
are not implemented. Ethernet DHCP remains automatic; Win+N is a recovery editor.

Wi-Fi settings belong to the live account and use `persist=volatile`. NM may write
the profile into /run/NetworkManager/system-connections, which is live tmpfs, not
persistent /etc storage. It is removed on disconnect. Passwords are not placed in
argv, installer logs or target defaults. The installed system must connect again.
No new passwordless root/network grant is introduced: active-session permissions
and the profile's own-user restriction are used. Network access is not inferred
solely from an IP address; the installation worker still checks repositories.

## Requirements

- x86-64 computer or virtual machine; **UEFI**, Secure Boot disabled. In a VM
  use OVMF/UEFI firmware, not legacy BIOS.
- Recommended: 2 CPU cores, 4 GiB RAM and 64 GiB storage (minimum 32 GiB).
  SATA/SCSI, NVMe, virtio and eMMC whole disks with 512/4096-byte logical sectors
  are recognized. Read-only targets, boot media and unsupported multi-device
  array members are excluded. Intel/AMD microcode and stock Linux firmware are included.
- Working internet/DHCP. Matching base-package archives are bundled as a cache,
  but repository refreshes and additional desktop packages still require internet;
  this is not an offline root-filesystem image deployment.
- **Back up files and any BitLocker recovery key first.** The default preservation
  mode uses an explicitly selected GPT unallocated region of at least 32 GiB.
  Shrink the desired volume in Windows beforehand; leave the released space
  unformatted. An already formatted empty NTFS volume is not unallocated space.
- The two explicitly labelled **Erase entire disk** modes still delete all
  existing partitions and operating systems on the selected disk. Their checkbox
  confirms whole-disk erasure, not preservation. Model, capacity, path and serial
  identify the target; no boot-media protection is removed.
  No host disks are ever attached by the project's test-VM launcher.

For physical testing, write the ISO as an image to a spare USB drive and boot it
in UEFI mode. Boot media and mounted disks are excluded from installation, even
when their partition is a nested device-mapper node. Missing boot-source or swap
inspection fails closed. Wi-Fi/network configuration is available with Win+N.
This remains a development build, not a claim of compatibility with every GPU,
wireless adapter or storage controller. Keep recovery media and backups available.

In Proxmox create a separate VM, choose OVMF, add an EFI variables disk with
pre-enrolled Secure Boot keys disabled, attach the ISO as CD/DVD and put CD/DVD
first in the boot order. Use the normal graphical console to complete the wizard.
After successful installation, shut down, eject the ISO and boot from the VM disk.
The installed SDDM catalogue contains only the selected desktops. SeqShell starts
only in the Seq Desktop Hyprland session, never in Plasma.

## Installed desktop graphics

The ISO includes signed stock Arch `nvidia-open`/`nvidia-utils` packages. A
PCI-matched udev rule loads NVIDIA DRM only for NVIDIA display hardware; its
module dependencies and GSP firmware are bundled in the initramfs. Other GPUs
retain their normal drivers. Kernel/userspace package dependencies must match.
The installed-system driver is selected independently from actual PCI IDs using
a reviewed NVIDIA open-module support table (including desktop RTX 4060 2882).
Supported NVIDIA devices receive the driver packages, DRM modeset/fbdev and early
KMS configuration; non-NVIDIA systems receive no NVIDIA target configuration.
Unknown/legacy NVIDIA IDs are refused rather than guessed. The baseline installer
CPU requirement remains x86-64; physical NVIDIA display/suspend testing is separate.
### GeForce 940MX development image

Pass `--legacy-nvidia-release /path/to/signed-snapshot` to `prepare_iso.py`
to build the variant for PCI ID `10de:134d`. Use the verified
`seqlinux-legacy-development` snapshot from the November build or its original
signed archive directory. The option checks the pinned public key, signatures
and checksums before staging the files. Keep driver archives out of Git.
The disposable build environment's pacman keyring must trust that same public
key before running mkarchiso. Leave signature checks enabled. Use a matching
stock Arch kernel and headers and verify DKMS in the booted image and target.
Without the option, the stock NVIDIA driver path remains the default.

Reference: [NVIDIA's supported GPU list](https://github.com/NVIDIA/open-gpu-kernel-modules/blob/615.71.09/README.md)
and [Hyprland NVIDIA setup](https://wiki.hypr.land/Nvidia/).

Seq Desktop starts its clients through the per-user `seq-render` helper. Auto
keeps normal GPU rendering on physical/virtio graphics. On vmwgfx it tests a real
tiny Quickshell Wayland surface; only a recognised graphics failure followed by a
successful software surface probe selects software client rendering. Results are
cached for the compositor session and invalidated by graphics/helper updates.
This does not change Hyprland's renderer or globally export software EGL options.

Settings > Rendering offers Auto, GPU and Software, with separate Save and Restart
actions. Win+Q starts the compatible terminal; Win+Shift+Q always starts a software
terminal, even after an unusable forced GPU preference.
`~/.local/bin/seq-render set auto` and `~/.local/bin/seqshell-session start`
restore Auto from that terminal,
including resetting a failed service's restart-rate limit.
Running applications retain their renderer until reopened. This is a workaround
for the tested VMSVGA/vmwgfx buffer-import failure, not a claim that every 3D app or
every VirtualBox graphics mode works. Failed shell startup retains a small,
SeqLinux-styled Waybar recovery panel; the old packages remain installed.

## Installation contract

The native UI runs as `seq-installer`, not root. Fixed, no-argument polkit helpers
authorize installation (`seq-installer-worker`) and read-only block/LVM inspection
(`seq-installer-inspect`) in the ISO's active local session.
There is no general passwordless sudo or root Python-interpreter permission.
The worker independently requires the correct ISO marker/kernel parameters,
UEFI, x86-64, reviewed archinstall **4.5**, a matching unmounted whole disk and
an explicit storage-plan checkbox. The UI shows and automatically binds the selected
device path; no typed confirmation is required. The root worker rechecks
live-media protection, mount/holder/swap use, disk identity, Linux disk sequence,
partition metadata and filesystem signatures immediately before writes. A changed
or reconnected disk invalidates the previous confirmation.

In preservation mode, the chosen unallocated region has its own fingerprint.
The inspected GPT geometry and existing partition UUIDs/types/names/flags are
part of disk identity. Only the worker resolves a region ID into geometry; QML
cannot provide arbitrary offsets or existing partitions to format. Reviewed
archinstall 4.5 receives exactly two new `create` modifications and `wipe=false`.
It preserves the GPT, then formats only the new partitions. Afterwards every old
entry must still match exactly, with only the planned two additions. A private
copy of the original table is kept under /run; this is not a data backup/rollback.

Preservation uses GRUB and a new 1 GiB SeqLinux EFI partition, not the Windows ESP.
Read-only mtools inspection recognizes Microsoft's fixed EFI loader path on FAT32
ESPs, including other disks. Fixed GRUB entries search validated filesystem UUIDs
and chainload Windows in place. No os-prober, NTFS mount or copied Windows loader
is used. Existing Windows firmware entries are checked before/after and are not
deleted. SeqLinux adds its own entry and may change boot order; TPM/BitLocker can
request a recovery key. Save that key and recovery media before changing Secure
Boot or boot configuration. Windows and SeqLinux must both use UEFI.

Unmounted LVM volumes may be active: complete, local VGs whose PVs all lie on the
selected disk are fingerprinted with PV/VG/LV UUIDs and metadata sequence. After
repository preflight, deactivation selects the VG UUID and restricts `--devices`
to its verified PVs. Inspection then requires no remaining active mappings or
holders and unchanged physical disk/partition identity before archinstall wipes
old labels. Cross-disk, partial, foreign/shared VGs and mounted/swap-backed storage
remain excluded, as do unsupported RAID/ZFS/Btrfs/bcache layouts. Other unmounted
USB disks are allowed; the installer medium and every backing device stay protected.

Automatic layout is GPT, 1 GiB FAT32 EFI at `/boot` and an ext4 root partition.
Custom layout supports EFI (512–4096 MiB), root (at least 20 GiB), and optional
ext4 `/home`, `/var`, `/srv` and `/opt` partitions (at least 1 GiB each). A size of
zero means remaining space and is allowed only for the last Linux partition.
Whole MiB alignment and GPT header reservations are computed independently in
the worker. Fixed-size layouts can leave unallocated space. Both modes create a
new partition table, deleting any old layout; neither preserves existing partitions.
Those are the explicit erasure modes, not the default preservation mode.

Choose systemd-boot or GRUB for UEFI; zram remains enabled without a disk swap
partition. GRUB installs a removable fallback and a SeqLinux firmware entry.
Its generated configuration is branded using preserved kernel arguments, not
search-and-replace on generated scripts. The selected bootloader is recorded for
the maintenance hook. Every requested mount is checked against its device,
filesystem and fstab record before the installation can succeed.

Seq Desktop includes SeqShell and Seq Lock. Minimal Hyprland instead receives a
separate Lua configuration with Waybar/Wofi/SwayNC and Hyprlock; it never receives
Quickshell or SeqShell defaults. Either can include Plasma as an additional
session; Plasma alone is also supported. Session catalogues contain only the
selected environments. The target is installed from clean packages. No live account,
installer kiosk, recovery autologins, installer polkit grant, Wi-Fi secret, history or `NOPASSWD` rule
is copied. System locale is English; selected XKB layouts are applied separately
to Seq Desktop and X11/Plasma settings. The early-boot Linux console remains US;
XKB IDs are not silently treated as console keymap names. The keyboard page
explains that distinction. No temporary boot of an unfinished target is needed.

Passwords pass through a private stdin pipe, are yescrypt-hashed in the authorized
worker, and reach archinstall through a sealed anonymous memory descriptor.
Plaintext passwords are not written to configuration files, command lines or logs.
The form imposes no strength policy; Linux's own account-name validation runs in
a disposable prefix before disk modifications. An invalid account name is a real
preflight failure, not something the installer silently rewrites.

Progress shows actual stages with a busy indicator, not a timed fake percentage.
A zero engine exit alone is insufficient: target mounts, account/password, EFI
boot files, fstab, selected session files and enabled services are checked before
reporting success. No automatic reboot follows installation; a verified finish
exposes an explicit Restart action. Remove the ISO before restarting. During an active
job closing the UI is refused. A failed job must not be treated as a bootable
installation. Inspect the log and restart the installer environment before retrying.
There is no partial-install resume or rollback of erased disk data.

Common UI pages retain the six translated installer languages. Worker-specific
status/preflight/installation messages currently remain English. The standalone
`seq-installer/preview` remains timer-only and cannot request elevation.

## Rebuild and test boundaries

1. Compile against a **stock Arch sysroot**, including its glibc CRT objects:
   `bash distribution/build_installer <stock-airootfs> <native-build-directory>`.
   An already assembled ArchISO airootfs with Qt development files is suitable.
   Using a CachyOS host's CRT can add an x86-64-v3 requirement even when GCC's
   compilation default is x86-64 baseline. Run the Python and Qt Quick tests in
   `seq-installer/tests`. The packager rejects higher ISA requirements and RPATH.
2. Run `prepare_iso.py <new-build-directory> --binary <built-seq-installer>`.
   The builder now requires a signed SeqLinux snapshot (default:
   `outputs/pacman-2026.10.25-r1`; override with `--repository-release`). The
   public key and independently pinned fingerprint are committed under
   `distribution/repository/`. Never copy a private signing home into the build.
   Optional `--cache <private-project-work-cache>` avoids downloading again.
   Its package archives/signatures are also bundled in the ISO. The reviewed
   archinstall `on_pacstrap` hook seeds the mounted target's cache; ALPM still
   validates repository versions and signatures. It never extracts archives or
   skips package verification. Existing build trees are never overwritten.
3. Run `mkarchiso` as the regular user with explicit `-w`, `-o` and generated
   profile paths. ArchISO creates its own namespaces; do not wrap it in
   `unshare --map-root-user`, which makes it incorrectly take the root build path.
   Package signatures remain required. Build directories/cache stay separate
   from the host package database and the original `~/SeqLinux` ISO profile.
4. Inspect the ISO boot catalogue and root filesystem. `fetch_vm_tools` can
   extract signed QEMU tools privately without installing them on the host.
   `run_vm_test.py` creates a **new** sparse disk file and boots the ISO with no
   host block-device, filesystem-share or physical-device attachment.
5. `vm_control.py` talks only to the disposable VM's private QMP/guest sockets.
   It is test tooling, not shipped into the installed system or exposed on TCP.
   Include `run_vm_test.py --cpu-model kvm64 --display-model VGA` in startup
   validation; `-cpu host` alone hides accidentally inherited CPU requirements.
   `--disk-model nvme --sector-size 4096 --media-device usb` exercises NVMe/4Kn
   and USB image boot; `--disk-model sata` exercises physical-style partition names.
   `--tail-kib 512` adds a non-integral-MiB physical-style disk end. Include it
   in preservation regression tests: Archinstall 4.5 requires a complete 1 MiB
   tail reservation in addition to the actual GPT structures. Free-space plans
   intersect both bounds before alignment; no existing GPT entry is resized.
   `--memory 8192 --media-device usb` checks that copytoram does not remove source
   protection on higher-memory machines. Physical radio testing remains separate.

First-boot kiosk configuration is ISO-only. Installed-user defaults live under
`/etc/skel` and are also applied to the account created during installation.
BIOS boot, in-place resizing/conversion, replacing an existing single partition, encryption,
offline installation, Secure Boot signing and a public release are out of scope
for this development build. Physical model-specific compatibility must be tested
on spare hardware; successful VM installations do not replace that validation.
The ISO installs `seqlinux-keyring`, `seqlinux-branding`, and `seqlinux-terminal`
from the embedded signed snapshot; `seqshell` is installed only for Seq Desktop.
The installer verifies signatures before disk modification, installs the packages
before applying user defaults, and leaves QML/services under pacman ownership.
Only the four reviewed helper symlinks are allowed in fresh user homes. There are
no home QML/service copies to shadow future package updates.

Installed systems include `/etc/pacman.d/seqlinux.conf` from `/etc/pacman.conf`,
with `SigLevel = Required TrustedOnly` (database and packages). Normal full
`pacman -Syu` updates both official Arch packages and SeqLinux components. The
initial offline Seq package transaction does not contact the LAN repository;
official dependencies still need internet. Existing installed systems are not
migrated by rebuilding an ISO; see `packages/README.ru.md` for the explicit
backup/adoption/user migration procedure.

**Current repository scope is LAN-only:** `http://192.168.0.60/stable`, served
only to `192.168.0.0/24`. Updates outside that LAN will fail until a reachable
repository is configured. A public HTTPS domain/server and license review are
still required before sharing this as a public distribution. Do not disable
signature checking or add optimized third-party repositories to work around it.

Engine reference: [Arch Linux archinstall](https://github.com/archlinux/archinstall).
The adapter was checked against the signed 4.5-1 package, not legacy web examples.
