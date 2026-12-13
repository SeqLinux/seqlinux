"""Apply only packaged Seq defaults to an already verified target mount."""
import os
from pathlib import Path
import shutil
import stat
import json

from policy import DESKTOP_NAMES, Refused, desktop_profiles, partition_path
from branding import apply_branding


def within(root, relative):
    path = root / relative
    if not path.resolve().is_relative_to(root.resolve()):
        raise Refused("A target path escapes the installation root.")
    return path


def write(root, relative, content, mode=0o644):
    path = within(root, relative)
    path.parent.mkdir(parents=True, exist_ok=True)
    # Do not follow an existing absolute symlink into the live environment.
    if path.is_symlink():
        path.unlink()
    path.write_text(content)
    path.chmod(mode)


def account(root, username):
    records = [line.split(":") for line in within(root, "etc/passwd").read_text().splitlines()]
    record = next((item for item in records if item[0] == username), None)
    if not record or int(record[2]) < 1000 or not record[5].startswith("/home/"):
        raise Refused("The requested regular user was not created correctly.")
    shadow = within(root, "etc/shadow").read_text().splitlines()
    password = next((line.split(":")[1] for line in shadow if line.split(":")[0] == username), "")
    if not password.startswith("$y$"):
        raise Refused("The user password was not installed correctly.")
    return int(record[2]), int(record[3]), record[5].lstrip("/")


def apply_defaults(root, payload, choices):
    profiles = desktop_profiles(choices["desktop"])
    uid, gid, home = account(root, choices["username"])
    skel = within(root, "etc/skel")
    skel.mkdir(parents=True, exist_ok=True)
    write(root, "usr/share/seqlinux/branding/bootloader", choices.get("bootloader", "systemd-boot") + "\n")
    apply_branding(root, payload / "branding")
    shutil.copytree(payload / "common-skel", skel, dirs_exist_ok=True)
    fetch_path = skel / ".config/fastfetch/config.jsonc"
    if fetch_path.is_file():
        fetch = json.loads(fetch_path.read_text())
        release = json.loads((payload / "branding/release.json").read_text())
        desktop_name = " + ".join(DESKTOP_NAMES[name] for name in profiles)
        fetch["modules"][0]["format"] = "SeqLinux " + release["version"]
        if desktop_name:
            fetch["modules"][0]["format"] += " · " + desktop_name
        write(root, "etc/skel/.config/fastfetch/config.jsonc", json.dumps(fetch, indent=4) + "\n")
    layout = ",".join(filter(None, [choices["primaryKeyboard"], choices["secondaryKeyboard"]]))
    if "plasma" in profiles:
        write(root, "etc/skel/.config/kxkbrc", "[Layout]\nUse=true\nLayoutList=" + layout
              + "\nOptions=grp:win_space_toggle\nResetOldOptions=true\nSwitchMode=Global\n")
    if "gnome" in profiles:
        sources = [("xkb", name) for name in layout.split(",")]
        write(root, "usr/share/glib-2.0/schemas/99-seqlinux-input.gschema.override",
              f"[org.gnome.desktop.input-sources]\nsources={sources!r}\n")
        wallpaper = "file:///usr/share/backgrounds/seqlinux/default.png"
        write(root, "usr/share/glib-2.0/schemas/99-seqlinux-background.gschema.override",
              f"[org.gnome.desktop.background]\npicture-uri='{wallpaper}'\n"
              f"picture-uri-dark='{wallpaper}'\npicture-options='zoom'\n")
    if "seq" in profiles:
        shutil.copytree(payload / "skel", skel, dirs_exist_ok=True)
        # Layout IDs come from the shipped XKB catalogue, not arbitrary Lua text.
        write(root, "etc/skel/.config/hypr/seqlinux/keyboard.lua",
              'hl.config({input={kb_layout="' + layout + '",kb_options="grp:win_space_toggle"}})\n')
    if "hyprland" in profiles:
        shutil.copytree(payload / "minimal-skel", skel, dirs_exist_ok=True)
        write(root, "etc/skel/.config/hypr/keyboard.lua",
              'hl.config({input={kb_layout="' + layout + '",kb_options="grp:win_space_toggle"}})\n')
    home_path = within(root, home)
    home_path.mkdir(parents=True, exist_ok=True)
    shutil.copytree(skel, home_path, dirs_exist_ok=True, symlinks=True)
    for entry in [home_path, *home_path.rglob("*")]:
        if entry.is_symlink():
            # Only pacman-owned compatibility helpers may be linked in a fresh
            # home. Never dereference these links against the installer's root.
            helpers = ("seqshell-session", "seqshell-session-guard", "seq-render", "seq-lock")
            if (entry.relative_to(home_path).as_posix() != ".local/bin/" + entry.name
                    or entry.name not in helpers or entry.readlink() != Path("/usr/bin") / entry.name):
                raise Refused("Unexpected symlink in fresh user defaults.")
            os.lchown(entry, uid, gid)
        else:
            os.chown(entry, uid, gid)
    write(root, "etc/X11/xorg.conf.d/00-keyboard.conf",
          'Section "InputClass"\n Identifier "Seq keyboard"\n MatchIsKeyboard "on"\n'
          f' Option "XkbLayout" "{choices["primaryKeyboard"]}'
          + ("," + choices["secondaryKeyboard"] if choices["secondaryKeyboard"] else "")
          + '"\n Option "XkbOptions" "grp:win_space_toggle"\nEndSection\n')
    write(root, "etc/locale.conf", "LANG=en_US.UTF-8\n")
    # Keep early boot/TTY predictable; selected XKB layouts apply in graphical
    # sessions. Console layout names need their own mapping, not guessed XKB IDs.
    write(root, "etc/vconsole.conf", "KEYMAP=us\nFONT=default8x16\n")
    write(root, "etc/sudoers.d/10-seqlinux-wheel", "%wheel ALL=(ALL:ALL) ALL\n", 0o440)
    if profiles:
        configure_sessions(root, choices, profiles)
    # The target is freshly installed from packages, never copied from live root.
    forbidden = ["etc/sudoers.d/10-seqlinux-live", "etc/systemd/system/seq-live-setup.service",
                 "etc/seq-installer/vm-test", "etc/seq-installer/image", "etc/systemd/system/seq-installer-kiosk.service"]
    if any((root / name).exists() for name in forbidden):
        raise Refused("Live-only configuration leaked into the installed target.")


def configure_sessions(root, choices, profiles):
    selected = []
    if "seq" in profiles:
        write(root, "usr/share/wayland-sessions/seq-desktop.desktop",
              "[Desktop Entry]\nName=Seq Desktop\nComment=SeqLinux desktop environment\n"
              "Exec=/usr/bin/start-hyprland\nType=Application\nDesktopNames=Hyprland\n")
        selected.append("seq-desktop.desktop")
    if "hyprland" in profiles:
        write(root, "usr/share/wayland-sessions/seqlinux-hyprland.desktop",
              "[Desktop Entry]\nName=Hyprland (Minimal)\nComment=Hyprland without SeqShell\n"
              "Exec=/usr/bin/start-hyprland\nType=Application\nDesktopNames=Hyprland\n")
        selected.append("seqlinux-hyprland.desktop")
    if "plasma" in profiles:
        selected.append("plasma.desktop")
    if "gnome" in profiles:
        selected.append("gnome.desktop")
    catalog = within(root, "usr/local/share/seqlinux/wayland-sessions")
    catalog.mkdir(parents=True, exist_ok=True)
    for name in selected:
        if not within(root, "usr/share/wayland-sessions/" + name).is_file():
            raise Refused("A selected desktop session is missing: " + name)
        (catalog / name).symlink_to("/usr/share/wayland-sessions/" + name)
    write(root, "etc/sddm.conf.d/20-seqlinux-sessions.conf",
          "[Wayland]\nSessionDir=/usr/local/share/seqlinux/wayland-sessions\n")
    if choices["automaticLogin"]:
        write(root, "etc/sddm.conf.d/30-seqlinux-autologin.conf",
              f'[Autologin]\nUser={choices["username"]}\nSession={selected[0]}\nRelogin=false\n')

def verify_boot(root, bootloader="systemd-boot"):
    for relative in ("boot/vmlinuz-linux", "boot/initramfs-linux.img", "boot/EFI/BOOT/BOOTX64.EFI",
                     "etc/fstab", "etc/locale.conf"):
        if not within(root, relative).is_file():
            raise Refused("Required installed file is missing: " + relative)
    if bootloader == "grub":
        grub = within(root, "boot/grub/grub.cfg")
        if (not grub.is_file() or "menuentry" not in grub.read_text() or "SeqLinux" not in grub.read_text()
                or not within(root, "boot/EFI/SeqLinux/grubx64.efi").is_file()):
            raise Refused("GRUB configuration or SeqLinux EFI executable is missing.")
    elif not list(within(root, "boot/loader/entries").glob("*.conf")):
        raise Refused("No systemd-boot entry was created.")
    fstab = within(root, "etc/fstab").read_text()
    mounts = [line.split()[1] for line in fstab.splitlines() if line.strip() and not line.startswith("#")]
    if "/" not in mounts or "/boot" not in mounts:
        raise Refused("Root or EFI mount is missing from fstab.")


def verify_target_mounts(root, disk, layout, command):
    """Check every requested mount, not just the first two partitions."""
    fstab = within(root, "etc/fstab")
    if not fstab.is_file():
        raise Refused("The installed filesystem table is missing.")
    configured = {}
    for line in fstab.read_text().splitlines():
        fields = line.split()
        if fields and not fields[0].startswith("#") and len(fields) >= 3:
            configured[fields[1]] = fields[2]
    for row in layout:
        target = root if row["mountpoint"] == "/" else within(root, row["mountpoint"].lstrip("/"))
        query = command(["/usr/bin/findmnt", "--json", "--mountpoint", str(target),
                         "--output", "SOURCE,FSTYPE"])
        records = json.loads(query.stdout or "{}").get("filesystems", [])
        filesystem = "vfat" if row["filesystem"] == "fat32" else row["filesystem"]
        if configured.get(row["mountpoint"]) != filesystem:
            raise Refused("The requested partition is missing from fstab: " + row["mountpoint"])
        if (query.returncode or len(records) != 1 or records[0]["source"] != partition_path(disk, row["number"])
                or records[0]["fstype"] != filesystem):
            raise Refused("The requested target partition was not mounted correctly: " + row["mountpoint"])


def verify_permissions(root):
    for relative in (".", "etc", "usr", "var", "home"):
        path = within(root, relative)
        # systemd's shipped tmpfiles root.conf deliberately hardens '/' to 0555.
        # Both that mode and a conventional bootstrap 0755 are safe; neither
        # permits group/other writes. Do not override the distribution policy.
        modes = (0o555, 0o755) if relative == "." else (0o755,)
        if not path.is_dir() or stat.S_IMODE(path.stat().st_mode) not in modes:
            raise Refused("Incorrect permissions on installed system directory: /" + relative.strip("."))
    temporary = within(root, "tmp")
    if not temporary.is_dir() or stat.S_IMODE(temporary.stat().st_mode) != 0o1777:
        raise Refused("The installed /tmp directory must have sticky world-writable permissions.")
