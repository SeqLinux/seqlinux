"""Pure validation and planning. No commands, privileges or filesystem writes."""
from dataclasses import dataclass, asdict
import hashlib
import json
import re
import uuid

ENGINE_VERSION = "4.5"
MIB = 1024 ** 2
GIB = 1024 ** 3


class Refused(ValueError):
    """An actionable failure, never silently converted into installation success."""


@dataclass(frozen=True)
class Disk:
    path: str
    size: int
    sector: int
    identity: str
    model: str
    serial: str
    layout: str = ""
    contains_data: bool = False
    lvm: tuple = ()
    mappings: tuple = ()
    physical_layout: str = ""
    storage: str = ""
    preserve_reason: str = ""

    @property
    def id(self):
        value = json.dumps(asdict(self), sort_keys=True)
        return hashlib.sha256(value.encode()).hexdigest()

    def view(self):
        from free_space import gaps
        return {"id": self.id, "title": self.model or "Disk", "size": self.size / GIB,
                "detail": f"{self.path} · {self.size / GIB:g} GiB · Serial: {self.serial or 'unavailable'}"
                          + (" · Existing data" if self.contains_data else " · No recognized partitions")
                          + (" · LVM will be removed" if self.lvm else ""),
                "source": False, "path": self.path, "containsData": self.contains_data,
                "freeSpaces": gaps(self.storage, self.size), "preserveReason": self.preserve_reason,
                "existingPartitions": json.loads(self.storage)["partitions"] if self.storage else []}


def walk_devices(node):
    yield node
    for child in node.get("children", []):
        yield from walk_devices(child)


def eligible_disk(node, sys_path, protected=(), lvm_paths=(), mappings=()):
    """Whole local disks only. Mounted descendants protect their entire disk.

    Only independently verified, disk-local LVM descendants may be deactivated.
    Other device-mapper/RAID and multi-disk members protect their physical parent.
    """
    path = node.get("path", "")
    if not re.fullmatch(r"/dev/(?:vd[a-z]+|sd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+)", path):
        return False
    if node.get("type") != "disk" or node.get("ro") is not False or type(node.get("rm")) is not bool:
        return False
    for child in walk_devices(node):
        if (any(child.get("mountpoints") or []) or child.get("maj:min") in protected
                or (child.get("type") not in ("disk", "part") and
                    not (child.get("type") == "lvm" and child.get("path") in mappings))
                or (child.get("fstype") == "LVM2_member" and child.get("path") not in lvm_paths)
                or child.get("fstype") in ("zfs_member", "btrfs", "bcache")
                or (child.get("fstype") or "").endswith("_raid_member")):
            return False
    if type(node.get("size")) is not int or node["size"] < 32 * GIB:
        return False
    if node.get("log-sec") not in (512, 4096) or not node.get("maj:min"):
        return False
    return sys_path.startswith("/sys/devices/") and not sys_path.startswith("/sys/devices/virtual/")


def partition_path(disk, number):
    """Linux appends 'p' for whole-device names that already end in a digit."""
    return disk.path + ("p" if disk.path[-1].isdigit() else "") + str(number)


def confirm_erasure(choices, disk):
    if choices.get("confirmed") is not True or choices["diskId"] != disk.id or choices["eraseDevice"] != disk.path:
        raise Refused("Confirm the selected storage plan using the checkbox. Refresh if the disk changed.")
    if choices.get("installationMode") == "preserve":
        from free_space import plan
        plan(disk, choices.get("spaceId", ""))
        if choices.get("bootloader") != "grub":
            raise Refused("Free-space installation uses GRUB to support Windows on another EFI partition.")


def environment_errors(facts):
    errors = []
    if facts.get("architecture") != "x86_64":
        errors.append("This installer supports x86-64 computers and virtual machines only.")
    if facts.get("secureBoot") is not False:
        errors.append("Disable Secure Boot in firmware before installing this unsigned development image.")
    if facts.get("uefi") is not True:
        errors.append("Boot the installer in UEFI mode, not legacy BIOS/CSM.")
    if not facts.get("live"):
        errors.append("The live image was copied to RAM. Reboot with copytoram=n to keep the boot device protected."
                      if facts.get("copyToRam") else
                      "Boot the SeqLinux installer ISO; installation from an installed OS is disabled.")
    if facts.get("graphicsError"):
        errors.append(facts["graphicsError"])
    if facts.get("archinstall") != ENGINE_VERSION:
        errors.append(f"The reviewed archinstall {ENGINE_VERSION} is required; found {facts.get('archinstall') or 'none'}.")
    return errors


DESKTOP_NAMES = {
    "seq": "Seq Desktop",
    "hyprland": "Hyprland (Minimal)",
    "plasma": "KDE Plasma",
    "gnome": "GNOME",
}
LEGACY_DESKTOPS = {"both": ["seq", "plasma"], "hyprland-plasma": ["hyprland", "plasma"]}


def desktop_profiles(value):
    if isinstance(value, str):
        value = LEGACY_DESKTOPS.get(value, [value])
    if (not isinstance(value, list)
            or any(not isinstance(item, str) or item not in DESKTOP_NAMES for item in value)
            or len(value) != len(set(value))
            or {"seq", "hyprland"} <= set(value)):
        raise Refused("Choose supported desktop environments and only one Hyprland profile.")
    return tuple(name for name in DESKTOP_NAMES if name in value)


GRAPHICAL_SOFTWARE = frozenset({
    "firefox", "chromium", "thunderbird",
    "libreoffice-still", "okular",
    "vlc", "haruna", "obs-studio", "audacity", "kdenlive",
    "gimp", "krita", "inkscape",
    "telegram-desktop", "discord",
    "code", "kate",
    "dolphin", "ark", "keepassxc", "filelight",
})


def optional_software(choices):
    selected = choices.get("software", [])
    allowed = GRAPHICAL_SOFTWARE | {"git"} if desktop_profiles(choices["desktop"]) else {"git"}
    if (not isinstance(selected, list) or len(selected) > len(allowed)
            or any(not isinstance(name, str) or name not in allowed for name in selected)
            or len(set(selected)) != len(selected)):
        raise Refused("Choose supported additional software for the selected desktop.")
    return selected


def validate_choices(value, timezone_ids, keyboard_ids):
    if not isinstance(value, dict):
        raise Refused("Invalid installation choices.")
    expected = {"diskId", "timezone", "primaryKeyboard", "secondaryKeyboard", "desktop", "username",
                "hostname", "automaticLogin", "confirmed", "bootloader", "installationMode", "partitions", "eraseDevice"}
    if set(value) - {"spaceId", "software"} != expected:
        raise Refused("Unknown or missing installation fields.")
    for key in expected - {"automaticLogin", "confirmed", "desktop", "partitions"}:
        if not isinstance(value[key], str):
            raise Refused(f"Invalid {key}.")
    if value["confirmed"] is not True or type(value["automaticLogin"]) is not bool:
        raise Refused("Explicit disk-erasure confirmation is required.")
    if value["timezone"] not in timezone_ids:
        raise Refused("Choose a known timezone.")
    if value["primaryKeyboard"] not in keyboard_ids:
        raise Refused("Choose a known keyboard layout.")
    secondary = value["secondaryKeyboard"]
    if secondary and (secondary not in keyboard_ids or secondary == value["primaryKeyboard"]):
        raise Refused("Choose a different secondary keyboard layout.")
    if not desktop_profiles(value["desktop"]) and value["automaticLogin"]:
        raise Refused("Automatic sign-in requires a desktop environment.")
    optional_software(value)
    if value["bootloader"] not in ("systemd-boot", "grub"):
        raise Refused("Choose systemd-boot or GRUB.")
    from partitioning import validate_request
    rows = validate_request(value["installationMode"], value["partitions"])
    space = value.get("spaceId", "")
    if (not isinstance(space, str) or (value["installationMode"] == "preserve"
            and not re.fullmatch(r"[0-9a-f]{64}", space))
            or (value["installationMode"] != "preserve" and space)):
        raise Refused("Choose an inspected unallocated region for free-space installation.")
    # These delimiters cannot be represented safely in passwd/chpasswd records.
    # Shadow's actual username validation is also run in an isolated prefix.
    name = value["username"]
    if not name.strip() or any(char in name for char in ":\n\r\x00/"):
        raise Refused("This username cannot be represented by Linux account files.")
    if not re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", value["hostname"]):
        raise Refused("Invalid computer name.")
    return {**value, "partitions": rows}


BASE_PACKAGES = ["base", "linux", "linux-firmware", "sudo", "networkmanager", "qemu-guest-agent",
                 "wpa_supplicant", "intel-ucode", "amd-ucode", "fastfetch", "python",
                 "bash-completion", "fzf", "starship", "less"]
GRAPHICAL_PACKAGES = ["sddm", "mesa", "pipewire", "pipewire-alsa", "pipewire-pulse", "wireplumber",
                      "polkit-kde-agent", "noto-fonts", "noto-fonts-emoji", "xdg-user-dirs",
                      "kitty", "upower", "rtkit", "adwaita-icon-theme", "breeze-cursors",
                      "qt6-svg", "qt6-declarative", "xorg-xsetroot", "ttf-jetbrains-mono-nerd"]
SEQ_PACKAGES = ["hyprland", "quickshell", "qt6-svg", "qt6-imageformats", "qt6-wayland", "awww", "hypridle", "hyprlock",
                "swaync", "waybar", "wofi", "brightnessctl", "bluez", "bluez-utils", "python",
                "python-gobject", "python-dasbus", "wl-clipboard", "cliphist", "grim", "slurp", "swappy",
                "playerctl", "udiskie", "xdg-utils", "xdg-desktop-portal-hyprland"]
SEQ_PACKAGES += ["ttf-nerd-fonts-symbols-mono"]
PLASMA_PACKAGES = ["plasma-desktop", "systemsettings", "plasma-nm", "plasma-pa", "bluedevil", "kscreen",
                   "xdg-desktop-portal-kde"]
HYPRLAND_PACKAGES = [package for package in SEQ_PACKAGES if package not in
                    ("quickshell", "qt6-imageformats", "python-gobject", "python-dasbus", "ttf-nerd-fonts-symbols-mono")]


GNOME_PACKAGES = ["gnome-shell", "gnome-session", "gnome-control-center", "nautilus",
                  "gnome-console", "xdg-desktop-portal-gnome", "bluez", "malcontent"]


def packages_for(desktop):
    profiles = desktop_profiles(desktop)
    result = list(BASE_PACKAGES)
    if profiles:
        result += GRAPHICAL_PACKAGES
    for name in profiles:
        result += {"seq": SEQ_PACKAGES, "hyprland": HYPRLAND_PACKAGES,
                   "plasma": PLASMA_PACKAGES, "gnome": GNOME_PACKAGES}[name]
    return sorted(set(result))


def archinstall_config(choices, disk, virtualization="none"):
    """Build the reviewed 4.5 schema, not the outdated upstream sample JSON."""
    profiles = desktop_profiles(choices["desktop"])
    confirm_erasure(choices, disk)
    from partitioning import plan
    layout = plan(choices["installationMode"], choices["partitions"], disk, choices.get("spaceId", ""))
    def partition(start, length, filesystem, mount, flags):
        return {"obj_id": str(uuid.uuid4()), "status": "create", "type": "primary",
                "start": {"value": start, "unit": "MiB", "sector_size": {"value": disk.sector, "unit": "B"}},
                "size": {"value": length, "unit": "MiB", "sector_size": {"value": disk.sector, "unit": "B"}},
                "fs_type": filesystem, "mountpoint": mount, "mount_options": [], "flags": flags,
                "dev_path": None, "btrfs": []}
    return {"version": ENGINE_VERSION, "script": "guided", "archinstall-language": "English",
            "disk_config": {"config_type": "manual_partitioning", "device_modifications": [
                {"device": disk.path, "wipe": choices["installationMode"] != "preserve", "partitions": [
                    partition(row["startMiB"], row["sizeMiB"], row["filesystem"], row["mountpoint"],
                              ["boot", "esp"] if row["mountpoint"] == "/boot" else []) for row in layout]}]},
            "bootloader_config": {"bootloader": "Grub" if choices["bootloader"] == "grub" else "Systemd-boot",
                                  "uki": False, "removable": choices["bootloader"] == "grub"},
            # An empty console layout skips upstream's temporary nspawn boot of
            # the unfinished base system. We own static console/XKB setup below;
            # XKB IDs are not interchangeable with Linux console keymap names.
            "locale_config": {"kb_layout": "", "sys_lang": "en_US", "sys_enc": "UTF-8"},
            "hostname": choices["hostname"], "kernels": ["linux"], "timezone": choices["timezone"],
            "network_config": {"type": "nm"}, "swap": {"enabled": True, "algorithm": "zstd"},
            "packages": sorted(set(packages_for(choices["desktop"]) + optional_software(choices) +
                                    (["grub", "efibootmgr"] if choices["bootloader"] == "grub" else []))),
            "services": ["NetworkManager"] + (["sddm"] if profiles else [])
                        + (["qemu-guest-agent"] if virtualization in ("kvm", "qemu", "bochs") else [])
                        + (["bluetooth"] if any(name in profiles for name in ("seq", "hyprland", "gnome")) else []),
            "custom_commands": []}
