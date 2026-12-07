#!/usr/bin/env python3
"""Create reviewable makepkg inputs from project sources, never from a home clone."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import tarfile

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
NOTICE = ("Original SeqLinux software is licensed under GPL-3.0-only; see LICENSE.\n"
          "See LICENSE-STATUS.md for artwork exclusions and release-review requirements.\n"
          "Third-party runtime dependencies retain their own licenses and are not bundled here.\n")


def copy(source, destination, executable=False):
    if source.is_symlink():
        raise ValueError("Source symlinks are not accepted: " + str(source))
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)
    destination.chmod(0o755 if executable else 0o644)


def tree(source, destination):
    for item in sorted(source.rglob("*")):
        if item.is_symlink():
            raise ValueError("Unexpected source symlink: " + str(item))
        if item.is_file() and "__pycache__" not in item.parts and item.suffix != ".pyc":
            copy(item, destination / item.relative_to(source))


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def prepare(destination, pkgrel=3):
    if type(pkgrel) is not int or not 1 <= pkgrel <= 99999:
        raise ValueError("pkgrel must be an integer between 1 and 99999")
    if destination.exists():
        raise ValueError("Choose a new build directory; no existing build is overwritten")
    destination.mkdir(parents=True)
    payload = destination / "payload"
    shell = payload / "seqshell"
    for name in ("seqlinux", "seq-lock"):
        tree(ROOT / name, shell / "usr/share/quickshell" / name)
        config = shell / "etc/xdg/quickshell" / name
        config.parent.mkdir(parents=True, exist_ok=True)
        config.symlink_to("/usr/share/quickshell/" + name)
    for name in ("seqshell-session", "seqshell-session-guard", "seq-render", "seq-lock"):
        copy(ROOT / "integration/bin" / name, shell / "usr/bin" / name, True)
    copy(HERE / "seqshell-migrate", shell / "usr/bin/seqshell-migrate", True)
    for name in ("seqshell.service", "seqshell-fallback.service"):
        text = (ROOT / "integration/systemd/user" / name).read_text()
        write(shell / "usr/lib/systemd/user" / name, text.replace("%h/.local/bin/", "/usr/bin/"))
    for name in ("render-probe", "fallback-waybar"):
        tree(ROOT / "integration" / name, shell / "usr/share/seqlinux" / name)
    # Existing QML uses ~/.local/bin helpers. Migration creates compatibility links;
    # new users receive the same links from skel without copying executable code.
    for name in ("seqshell-session", "seqshell-session-guard", "seq-render", "seq-lock"):
        link = shell / "etc/skel/.local/bin" / name
        link.parent.mkdir(parents=True, exist_ok=True)
        link.symlink_to("/usr/bin/" + name)

    brand = payload / "seqlinux-branding"
    assets = ROOT / "distribution/branding"
    copy(assets / "assets/logo.txt", brand / "usr/share/seqlinux/branding/logo.txt")
    copy(assets / "assets/logo.svg", brand / "usr/share/icons/hicolor/scalable/apps/seqlinux.svg")
    copy(assets / "assets/wallpaper.png", brand / "usr/share/backgrounds/seqlinux/default.png")
    tree(assets / "assets/wallpapers", brand / "usr/share/backgrounds/seqlinux")
    tree(assets / "sddm/seqlinux", brand / "usr/share/sddm/themes/seqlinux")
    release = json.loads((assets / "release.json").read_text())
    # This package deliberately does not own os-release or the installer's old
    # release.json. It cannot silently replace distro identity or boot entries.
    write(brand / "usr/share/seqlinux/branding/package-release.json", json.dumps(release, indent=2) + "\n")
    fetch = json.loads((assets / "fastfetch.jsonc").read_text().replace("@VERSION@", release["version"]))
    write(brand / "etc/xdg/fastfetch/config.jsonc", json.dumps(fetch, indent=4) + "\n")
    terminal = payload / "seqlinux-terminal"
    spec = importlib.util.spec_from_file_location("terminal_stage", ROOT / "distribution/terminal/stage.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.stage(terminal)
    for name in ("seqshell", "seqlinux-branding", "seqlinux-terminal"):
        write(payload / name / "usr/share/licenses" / name / "NOTICE", NOTICE)
        for document in ("LICENSE", "LICENSE-STATUS.md"):
            copy(ROOT / document, payload / name / "usr/share/licenses" / name / document)
    archive = destination / "payload.tar.gz"
    with tarfile.open(archive, "w:gz", format=tarfile.PAX_FORMAT, dereference=False) as output:
        def normalize(info):
            info.uid = info.gid = 0
            info.uname = info.gname = "root"
            return info
        output.add(payload, arcname="payload", filter=normalize)
    checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
    write(destination / "PKGBUILD", (HERE / "PKGBUILD.in").read_text().replace("@SHA256@", checksum)
          .replace("pkgrel=1\n", f"pkgrel={pkgrel}\n"))
    write(destination / "source-manifest.json", json.dumps({"sha256": checksum,
          "source": "allowlisted project files", "licenseReviewRequired": True}, indent=2) + "\n")
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--pkgrel", type=int, default=3, help="Increment whenever rebuilding the same pkgver with changes")
    args = parser.parse_args()
    print(prepare(args.destination.absolute(), args.pkgrel))
