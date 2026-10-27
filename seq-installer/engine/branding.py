"""Shared installed-system identity and boot-entry branding; never edits kernel arguments."""
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys


def target_file(root, relative):
    root = root.resolve()
    relative = Path(relative)
    if relative.is_absolute() or ".." in relative.parts:
        raise ValueError("Invalid branding destination")
    parent = root / relative.parent
    if not parent.resolve().is_relative_to(root):
        raise ValueError("A branding parent escapes the target")
    parent.mkdir(parents=True, exist_ok=True)
    return parent / relative.name


def write_file(root, relative, value, mode=0o644):
    path = target_file(root, relative)
    # Replace the leaf itself, never follow an absolute os-release symlink into live root.
    if path.is_symlink():
        path.unlink()
    path.write_bytes(value if isinstance(value, bytes) else value.encode())
    path.chmod(mode)


def load_release(path):
    release = json.loads(path.read_text())
    if set(release) != {"name", "id", "version", "build", "channel"}:
        raise ValueError("Invalid SeqLinux release metadata")
    if any(not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9 ._-]+", value)
           for value in release.values()):
        raise ValueError("Unsafe SeqLinux release metadata")
    if release["id"] != "seqlinux" or release["name"] != "SeqLinux":
        raise ValueError("Unexpected distribution identity")
    return release


def apply_identity(root, release):
    contents = (f'NAME="{release["name"]}"\nPRETTY_NAME="{release["name"]}"\n'
                f'ID={release["id"]}\nID_LIKE=arch\nVERSION="{release["version"]}"\n'
                f'VERSION_ID={release["version"]}\nBUILD_ID={release["build"]}\n'
                'LOGO=seqlinux\nANSI_COLOR="0;32"\n')
    for relative in ("etc/os-release", "usr/lib/os-release"):
        write_file(root, relative, contents)
    write_file(root, "etc/lsb-release",
               f'DISTRIB_ID=SeqLinux\nDISTRIB_RELEASE={release["version"]}\n'
               'DISTRIB_DESCRIPTION="SeqLinux"\n')
    write_file(root, "etc/issue", "SeqLinux \\r (\\l)\n\n")
    write_file(root, "etc/issue.net", "SeqLinux\n")


def brand_boot(root):
    directory = root / "boot/loader/entries"
    marker = root / "usr/share/seqlinux/branding/bootloader"
    selection = marker.read_text().strip() if marker.is_file() else ""
    if selection and selection not in ("systemd-boot", "grub"):
        raise ValueError("Unsupported installed bootloader metadata")
    if selection == "grub" or (not selection and not directory.is_dir()):
        grub = root / "boot/grub/grub.cfg"
        if grub.is_file():
            if grub.is_symlink() or not grub.resolve().is_relative_to(root.resolve()):
                raise ValueError("GRUB configuration escapes the target")
            config = target_file(root, "etc/default/grub")
            text = config.read_text() if config.is_file() and not config.is_symlink() else ""
            values = {"GRUB_DISTRIBUTOR": '"SeqLinux"', "GRUB_TIMEOUT": "3",
                      "GRUB_TIMEOUT_STYLE": "menu", "GRUB_DISABLE_OS_PROBER": "true",
                      "GRUB_COLOR_NORMAL": '"light-gray/black"',
                      "GRUB_COLOR_HIGHLIGHT": '"black/green"'}
            for key, value in values.items():
                text = re.sub(r"^" + key + r"=.*\n?", "", text, flags=re.MULTILINE)
                text = text.rstrip() + f"\n{key}={value}\n"
            write_file(root, "etc/default/grub", text)
            return True
        return False
    if not directory.is_dir():
        return False
    if not directory.resolve().is_relative_to(root.resolve()):
        raise ValueError("Boot entries escape the target")
    for entry in sorted(directory.glob("*.conf")):
        if entry.is_symlink():
            raise ValueError("Unexpected boot-entry symlink")
        text = entry.read_text()
        kernel = re.search(r"^linux\s+\S*vmlinuz-([^\s/]+)", text, re.MULTILINE)
        if not kernel:
            continue  # Preserve firmware, Windows and other non-Linux entries.
        title = "SeqLinux"
        if kernel[1] != "linux":
            title += " (" + kernel[1] + ")"
        if "fallback" in text.lower():
            title += " (fallback)"
        text, count = re.subn(r"^title\s+.*$", "title " + title, text, flags=re.MULTILINE)
        if not count:
            text = "title " + title + "\n" + text
        if not re.search(r"^sort-key\s", text, re.MULTILINE):
            text += "\nsort-key seqlinux\n"
        write_file(root, str(entry.relative_to(root)), text)
    loader = target_file(root, "boot/loader/loader.conf")
    text = loader.read_text() if loader.is_file() and not loader.is_symlink() else ""
    keys = r"(?:auto-firmware|auto-reboot|auto-poweroff|timeout)"
    text = re.sub(r"^" + keys + r"\s+.*\n?", "", text, flags=re.MULTILINE).rstrip()
    write_file(root, "boot/loader/loader.conf", text +
               "\ntimeout 3\nauto-firmware no\nauto-reboot no\nauto-poweroff no\n")
    return True


def apply_branding(root, payload):
    release = load_release(payload / "release.json")
    system = payload / "system"
    if not system.is_dir():
        raise ValueError("The SeqLinux branding payload is missing")
    for source in sorted(system.rglob("*")):
        if source.is_symlink():
            raise ValueError("Unexpected branding payload symlink")
        if source.is_file():
            mode = 0o755 if source.stat().st_mode & stat.S_IXUSR else 0o644
            write_file(root, str(source.relative_to(system)), source.read_bytes(), mode)
    write_file(root, "usr/share/seqlinux/branding/release.json", json.dumps(release, indent=2) + "\n")
    apply_identity(root, release)
    if not brand_boot(root):
        raise ValueError("The target has no EFI boot entries to brand")


def main():
    if os.geteuid() != 0 or sys.argv[1:] not in ([], ["--identity-only"]):
        raise SystemExit("SeqLinux branding maintenance requires root and a supported mode.")
    root = Path("/")
    release = load_release(root / "usr/share/seqlinux/branding/release.json")
    apply_identity(root, release)
    if "--identity-only" not in sys.argv:
        if not brand_boot(root):
            raise SystemExit("Identity refreshed, but no supported bootloader was found. Check the EFI mount.")
        marker = root / "usr/share/seqlinux/branding/bootloader"
        if ((marker.is_file() and marker.read_text().strip() == "grub") or
                (not marker.exists() and not (root / "boot/loader/entries").is_dir()
                 and (root / "boot/grub/grub.cfg").is_file())):
            subprocess.run(["/usr/bin/grub-mkconfig", "-o", "/boot/grub/grub.cfg"], check=True)


if __name__ == "__main__":
    main()
