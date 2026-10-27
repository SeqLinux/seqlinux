"""Stage a verified public repository snapshot without private signing material."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

SOURCE = Path(__file__).resolve().parent
ROOT = SOURCE.parents[1]
sys.path.insert(0, str(ROOT / "seq-installer/engine"))
from repository import verify


def stage(root, payload, snapshot):
    config = json.loads((SOURCE / "config.json").read_text())
    archives = verify(snapshot, SOURCE / "seqlinux-release.asc", config["fingerprint"])
    destination = payload / "repository"
    destination.mkdir()
    for name in ("config.json", "seqlinux-release.asc"):
        shutil.copyfile(SOURCE / name, destination / name)
    release = destination / "release"
    release.mkdir()
    # Keep the exact signed snapshot. No home directories, agents or private keys.
    for source in snapshot.iterdir():
        if source.is_symlink() or not source.is_file():
            raise ValueError("Unexpected repository snapshot entry")
        if source.name not in {"SHA256SUMS", "SHA256SUMS.sig"}:
            checksums = (snapshot / "SHA256SUMS").read_text()
            if "  " + source.name + "\n" not in checksums:
                raise ValueError("Unlisted file in repository snapshot")
        shutil.copyfile(source, release / source.name)
    # ArchISO's pacman-init --populate imports these public-only trust files.
    for name in ("seqlinux.gpg", "seqlinux-trusted", "seqlinux-revoked"):
        target = root / "usr/share/pacman/keyrings" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(subprocess.run(["bsdtar", "-xOf", str(archives["seqlinux-keyring"]),
                                          "usr/share/pacman/keyrings/" + name],
                                         check=True, capture_output=True).stdout)
    # Pacman, not the installer, must own the system components. Keep only the
    # installer's identity/bootloader activation files and user-editable defaults.
    system = payload / "branding/system"
    for package in ("seqlinux-branding", "seqlinux-terminal"):
        files = subprocess.run(["bsdtar", "-tf", str(archives[package])],
                               check=True, text=True, capture_output=True).stdout.splitlines()
        for relative in files:
            if relative.startswith("/") or ".." in Path(relative).parts:
                raise ValueError("Unsafe package member")
            target = system / relative
            if target.is_file():
                target.unlink()
    skel = payload / "skel"
    for relative in (".config/quickshell", ".config/systemd/user", ".local/share/seqlinux/render-probe",
                     ".local/share/seqlinux/fallback-waybar"):
        shutil.rmtree(skel / relative)
    for name in ("seqshell-session", "seqshell-session-guard", "seq-render", "seq-lock"):
        (skel / ".local/bin" / name).unlink()
    return archives
