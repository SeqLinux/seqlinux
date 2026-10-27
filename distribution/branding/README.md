# SeqLinux branding

`release.json` is the identity source for new images and installed systems. Update
the build identifier alongside `iso/profiledef.sh` when publishing a new image.
Assets are project-owned copies, not dependencies on a developer's home directory.

`prepare_iso.py` stages two separate sets of defaults: system-owned files and
common user defaults. Provisioning installs these only into the verified target
root. The live image receives identity, wallpaper and cursor defaults separately;
it never receives an installed-system display manager configuration.

The shared `engine/branding.py` implementation writes release metadata and changes
only Linux boot entry titles. Kernel arguments, initrd paths and entry filenames
are preserved. A pacman hook reapplies identity after filesystem or kernel updates.
The public helper accepts no arbitrary paths or arguments.

The SDDM theme uses Qt 6 standard controls. `sddm.login` remains responsible for
authentication; no passwords are stored by the theme. Its injectable model adapters
support standalone visual and interaction tests. Session selection uses SDDM's
original model index, not a hard-coded session name.

The original SeqLinux wallpaper is shared by SeqShell, SDDM and Plasma defaults.
SeqShell restores the default only when no user-selected wallpaper exists. Plasma
receives a discoverable wallpaper package and a first-run desktop layout, retaining
its own panel and session rather than starting SeqShell.

Breeze cursors are installed from signed Arch packages. Hyprland uses Xcursor mode
and sets the cursor once on startup. KDE and GTK defaults use the same theme.

Fastfetch uses the laptop owner's chosen module layout, spacing and ASCII logo.
The release header is generated from `release.json` and the installed desktop
selection instead of a hard-coded version. Each new user receives an editable
logo/config copy; the system config uses a portable `/usr/share` asset path.
The developer's live home configuration is never modified by staging defaults.
`neofetch` is a small compatibility command that launches Fastfetch; it does not
emulate Neofetch flags.

## Checks

```sh
python3 -B -m unittest discover -s seq-installer/tests -p '*Test.py'
mkdir -p /tmp/seq-greeter-qa
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input distribution/branding/tests
/usr/lib/qt6/bin/qmllint distribution/branding/sddm/seqlinux/Main.qml distribution/branding/sddm/seqlinux/components/*.qml
```

These tests do not replace a real SDDM login and first-boot check in a disposable
virtual machine. Never test disk provisioning against the developer's host disks.
