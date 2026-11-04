"""Stage terminal defaults without reading or modifying a developer's home."""
from pathlib import Path
import shutil

SOURCE = Path(__file__).resolve().parent


def stage(system, skel=None):
    directory = system / "usr/share/seqlinux/terminal"
    directory.mkdir(parents=True, exist_ok=True)
    for name in ("kitty.conf", "starship.toml", "inputrc", "bashrc", "interactive.bash", "UPDATES.md", "update-menu.py"):
        shutil.copyfile(SOURCE / name, directory / name)
    binary = system / "usr/bin/seq-terminal"
    binary.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SOURCE / "seq-terminal", binary)
    binary.chmod(0o755)
    updater = system / "usr/bin/Update"
    shutil.copyfile(SOURCE / "Update", updater)
    updater.chmod(0o755)
    # A relative link keeps both names identical without depending on a user's shell.
    for name in ("update",):
        shortcut = system / "usr/bin" / name
        if shortcut.exists() or shortcut.is_symlink():
            if not shortcut.is_symlink() or shortcut.readlink() != Path("Update"):
                raise ValueError("Refusing to replace an existing update command: " + str(shortcut))
        else:
            shortcut.symlink_to("Update")
    desktop = system / "usr/share/applications/org.seqlinux.Terminal.desktop"
    desktop.parent.mkdir(parents=True, exist_ok=True)
    desktop.write_text("[Desktop Entry]\nType=Application\nName=Seq Terminal\n"
                       "Comment=SeqLinux terminal with completion and searchable history\n"
                       "Exec=seq-terminal\nIcon=utilities-terminal\nTerminal=false\nCategories=System;TerminalEmulator;\n")
    if skel is not None:
        stage_user_defaults(skel)


def stage_user_defaults(skel):
    """Stage user preferences separately from pacman-owned system files."""
    if skel is not None:
        defaults = {
            ".bashrc": "# Personal overrides can follow this line.\nsource /usr/share/seqlinux/terminal/bashrc\n",
            ".inputrc": "$include /etc/inputrc\n$include /usr/share/seqlinux/terminal/inputrc\n",
            ".config/kitty/kitty.conf": "# Personal overrides can follow this include.\ninclude /usr/share/seqlinux/terminal/kitty.conf\n",
        }
        for relative, content in defaults.items():
            path = skel / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            if path.exists():
                raise ValueError("Refusing to replace existing terminal defaults: " + str(path))
            path.write_text(content)
