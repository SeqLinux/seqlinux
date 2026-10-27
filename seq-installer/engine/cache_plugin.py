"""Seed pacstrap's target cache from the ISO; never unpack or trust archives here.

ALPM still checks the repository version and mandatory package signatures. This
hook only avoids redownloading matching archives, using archinstall's public
on_pacstrap extension point rather than changing its installation implementation.
"""
from pathlib import Path
import shutil
import stat

__archinstall__version__ = 4.5
SOURCE = Path("/usr/share/seq-installer/package-cache")
TARGET = Path("/mnt/seq-install")


def seed(source, target, require_mount=True):
    if not source.is_dir():
        return 0
    if require_mount and not target.is_mount():
        raise RuntimeError("The package cache may only be seeded into the mounted installation target")
    destination = target / "var/cache/pacman/pkg"
    if not destination.resolve().is_relative_to(target.resolve()):
        raise RuntimeError("The target package cache escapes the installation root")
    destination.mkdir(parents=True, exist_ok=True, mode=0o755)
    count = 0
    for entry in source.iterdir():
        if not (entry.name.endswith(".pkg.tar.zst") or entry.name.endswith(".pkg.tar.zst.sig")):
            continue
        if entry.is_symlink() or not stat.S_ISREG(entry.lstat().st_mode):
            raise RuntimeError("The bundled package cache contains an unexpected file type")
        result = destination / entry.name
        if result.is_symlink():
            raise RuntimeError("Unexpected symlink in target package cache")
        if not result.exists():
            shutil.copyfile(entry, result)
            result.chmod(0o644)
            count += 1
    return count


class Plugin:
    def __init__(self):
        self.seeded = False

    def on_pacstrap(self, packages):
        if not self.seeded:
            count = seed(SOURCE, TARGET)
            print(f"Seq Installer: seeded {count} bundled package-cache files; ALPM signature checks remain required.", flush=True)
            self.seeded = True
        return packages
