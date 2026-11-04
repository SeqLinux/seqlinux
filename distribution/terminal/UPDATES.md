# Update commands

`Update` (or lowercase `update`) opens an English terminal menu: full system upgrade, SeqLinux components,
installed kernels / safe full upgrade, cached update list, and exit.

There are no separate `SeqUpdate` or `sequpdate` commands. Choose option 2 for
SeqLinux-only updates. SeqShell must already be installed as a pacman package and the
SeqLinux repository must be configured and trusted. Home QML copies are not
automatically migrated or overwritten.

The component operation keeps pacman-conf's resolved global configuration but
includes only the seqlinux repository and enforces Required TrustedOnly signatures.
It refreshes only this repository and targets only installed packages from this
allowlist: seqshell, seqlinux-keyring, seqlinux-branding, seqlinux-terminal.
Pacman verifies dependencies and asks for transaction confirmation. Existing
system dependencies are used; missing/newer Arch dependencies are not upgraded
in isolation. If required system dependencies cannot be satisfied, the command
fails and recommends a separate full system upgrade; it never silently switches
to updating everything.

The kernel menu explicitly offers a full system upgrade rather than an unsupported
kernel-only partial upgrade. This requires a separate default-No confirmation;
pacman then presents the complete transaction for confirmation as usual.

Full upgrades use pacman -Syu. No command bypasses signatures, dependency checks,
file conflicts, package locks or confirmation. AUR and Flatpak are not included.
Cached update listing does not refresh databases and may be out of date.

Source documentation:
- https://man.archlinux.org/man/pacman-conf.8.en
- https://man.archlinux.org/man/pacman.8.en
- https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported
