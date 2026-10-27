#!/usr/bin/env python3
"""Build a new signed repository snapshot; never change pacman or publish online."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

PACKAGE = re.compile(r"[a-z0-9][a-z0-9+_.-]*\.pkg\.tar\.zst")
FINGERPRINT = re.compile(r"(?:[0-9A-F]{40}|[0-9A-F]{64})")


def checked(command, **kwargs):
    return subprocess.run(command, check=True, **kwargs)


def verified(package, key):
    if package.is_symlink() or not package.is_file() or not PACKAGE.fullmatch(package.name):
        raise ValueError("Expected a regular .pkg.tar.zst archive: " + str(package))
    signature = Path(str(package) + ".sig")
    if signature.is_symlink() or not signature.is_file():
        raise ValueError("Missing regular detached signature: " + str(signature))
    result = checked(["gpg", "--batch", "--status-fd", "1", "--verify", str(signature), str(package)],
                     capture_output=True, text=True)
    valid = [line.split() for line in result.stdout.splitlines() if line.startswith("[GNUPG:] VALIDSIG ")]
    # A signing subkey's last VALIDSIG field identifies its primary key.
    if not any(key in (line[2], line[-1]) for line in valid):
        raise ValueError("Signature does not belong to the selected release key")


def publish(destination, packages, key, previous=None):
    key = key.upper()
    if not FINGERPRINT.fullmatch(key):
        raise ValueError("Use a full release-key fingerprint, not a short key ID")
    if destination.exists():
        raise ValueError("Choose a new snapshot directory; published snapshots are immutable")
    if not packages:
        raise ValueError("At least one package is required")
    if len({p.name for p in packages}) != len(packages):
        raise ValueError("Duplicate package archive names")
    for package in packages:
        if package.is_symlink() or not package.is_file() or not PACKAGE.fullmatch(package.name):
            raise ValueError("Invalid package archive: " + str(package))
    old = []
    if previous:
        if previous.is_symlink() or not previous.is_dir():
            raise ValueError("Use a real previous snapshot directory")
        old = sorted(previous.glob("*.pkg.tar.zst"))
        for package in old:
            verified(package, key)
    destination.mkdir(parents=True)
    # Keeping old filenames available prevents a database download immediately
    # before deployment from producing 404s when its package download follows.
    for package in old:
        for source in (package, Path(str(package) + ".sig")):
            shutil.copyfile(source, destination / source.name)
    current = []
    for package in packages:
        target = destination / package.name
        if target.exists():
            if target.read_bytes() != package.read_bytes():
                raise ValueError("Same package filename has different bytes; increment pkgrel")
        else:
            shutil.copyfile(package, target)
            checked(["gpg", "--local-user", key, "--detach-sign", "--output", str(target) + ".sig", str(target)])
        verified(target, key)
        current.append(target)
    checked(["repo-add", "--sign", "--key", key, str(destination / "seqlinux.db.tar.gz"),
             *(str(path) for path in current)])
    # Publish dereferenced database aliases for rsync/static hosting portability.
    for name in ("seqlinux.db", "seqlinux.files", "seqlinux.db.sig", "seqlinux.files.sig"):
        path = destination / name
        if path.is_symlink():
            content = path.read_bytes()
            path.unlink()
            path.write_bytes(content)
    exported = checked(["gpg", "--armor", "--export", key], capture_output=True).stdout
    if not exported:
        raise ValueError("Release public key export is empty")
    (destination / "seqlinux-release.asc").write_bytes(exported)
    manifest = {"schema": 1, "keyFingerprint": key, "packages": [p.name for p in current],
                "retainedPackages": [p.name for p in old if p.name not in {p.name for p in current}]}
    (destination / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    files = sorted(path for path in destination.iterdir() if path.is_file())
    sums = "".join(hashlib.sha256(path.read_bytes()).hexdigest() + "  " + path.name + "\n" for path in files)
    (destination / "SHA256SUMS").write_text(sums)
    checked(["gpg", "--local-user", key, "--detach-sign", "--output", str(destination / "SHA256SUMS.sig"),
             str(destination / "SHA256SUMS")])
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("packages", type=Path, nargs="+")
    parser.add_argument("--key", required=True, help="Full primary release-key fingerprint")
    parser.add_argument("--previous", type=Path, help="Previous snapshot; required for subsequent deployments to retain old package URLs")
    args = parser.parse_args()
    try:
        print(publish(args.destination.absolute(), args.packages, args.key, args.previous))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + "\n")
