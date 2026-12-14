# Update commands

Run `seqlinux update` to open the terminal menu or `seqlinux help` to see the available commands.

Run `seqlinux update --channel` and choose **1** for Stable, **2** for Testing,
or **0** to exit. The command changes the official server in
`/etc/pacman.d/seqlinux.conf` when included, or directly in `/etc/pacman.conf`.
Then run `sudo pacman -Syyu` to refresh the databases and upgrade. Switching
to Stable does not downgrade packages already installed from Testing.
`Update` and `update` also open the update menu.

Run `seqlinux update --status` (or `seqlinux update --Status`) to see the configured
channel and compare installed SeqLinux packages with the available versions in
the local pacman cache. The displayed timestamp belongs to the cached database
file. This command works offline and needs no elevated permissions.
In the status column, `✓` means the versions match and `↑` means the cache
contains a newer version.

| Option | Action |
| --- | --- |
| 1 | Update the whole system with `pacman -Syu`. |
| 2 | Update installed packages from the signed SeqLinux repository. |
| 3 | Update system packages while skipping `seqshell`, `seqlinux-keyring`, `seqlinux-branding`, and `seqlinux-terminal`. |
| 0 | Exit. |

Option 2 works on systems that have any of the SeqLinux packages installed.
Pacman upgrades installed packages and downloads newer versions as needed.
It can also download dependencies required for an upgrade. This option uses
only the SeqLinux repository and requires trusted signatures. If the upgrade
requires a newer system dependency, run a full update with option 1.

Option 3 refreshes the configured package databases and uses pacman's ignore
list to keep the four SeqLinux packages at their installed versions. If an
upgrade cannot satisfy dependencies, use option 1 to update together.

Pacman presents each transaction for confirmation. AUR and Flatpak are outside
this menu.
