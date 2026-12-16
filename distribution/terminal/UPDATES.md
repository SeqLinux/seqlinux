# Update commands

Run `seqlinux update` to open the terminal menu or `seqlinux help` to see the available commands.

Run `seqlinux update --channel` and choose **1** for Stable, **2** for Testing,
or **0** to exit. The command changes the official server in
`/etc/pacman.d/seqlinux.conf` when included, or directly in `/etc/pacman.conf`.
The menu offers to refresh the databases and upgrade immediately. Choose yes
to run `pacman -Syyu`, or no to keep the new channel and update later. Switching
to Stable does not downgrade packages already installed from Testing.
`Update` and `update` also open the update menu.

Run `seqlinux update --status` (or `seqlinux update --Status`) to see the configured
channel and compare installed SeqLinux packages with a fresh, signed database
from the official server. This command needs no elevated permissions and
leaves pacman's database untouched. If the live database is unavailable or
cannot be verified, the command labels its fallback as cached and shows the
cache timestamp. The cache can still reflect a previous channel.
In the status column, `✓` means the versions match and `↑` means a newer version
is available in the displayed database.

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
