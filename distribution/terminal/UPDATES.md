# Update commands

`sequpdate` and `update` are equivalent commands for a full pacman repository
refresh and system upgrade (`pacman -Syu`). A normal user is prompted by sudo;
root runs pacman directly. Pacman lists the transaction and asks for confirmation.
The wrapper preserves errors and does not retry, delete lock files, disable
signatures, add repositories, restart the desktop or reboot the computer.

Use `sequpdate --help` or `update --help` for help without starting an update.
Extra arguments are rejected; advanced operations can use pacman directly.

Only installed packages from configured pacman repositories are upgraded. The
SeqLinux repository must already be connected and trusted to receive SeqLinux
packages; these commands do not perform first-time migration from home QML copies.
The current LAN repository additionally requires access to its server network.
AUR and Flatpak are not included.

Both commands are staged by the seqlinux-terminal package and ISO terminal
defaults. Personal installations may place sequpdate in ~/.local/bin with a
relative update symlink; this does not automatically connect the package repository.
