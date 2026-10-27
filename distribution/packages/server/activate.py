#!/usr/bin/env python3
"""Verify a signed upload using an administrator-pinned keyring, then expose it."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess


def activate(root, upload, release, keyring, channel="testing"):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}", release) or release in (".", ".."):
        raise ValueError("Invalid release name")
    if channel not in ("stable", "testing"):
        raise ValueError("Invalid channel")
    if upload.is_symlink() or not upload.is_dir() or not keyring.is_file() or keyring.is_symlink():
        raise ValueError("A regular upload directory and pinned public keyring are required")
    if keyring.resolve().is_relative_to(root.resolve()) or keyring.resolve().is_relative_to(upload.resolve()):
        raise ValueError("The pinned keyring must be outside both the web root and uploaded snapshot")
    entries = list(upload.iterdir())
    if any(path.is_symlink() or not path.is_file() for path in entries):
        raise ValueError("Uploads may contain regular files only")
    subprocess.run(["gpgv", "--keyring", str(keyring.resolve()),
                    str(upload / "SHA256SUMS.sig"), str(upload / "SHA256SUMS")], check=True)
    listed = set()
    for line in (upload / "SHA256SUMS").read_text().splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  ([A-Za-z0-9][A-Za-z0-9+_.-]*)", line)
        if not match or match[2] in listed:
            raise ValueError("Invalid or duplicate checksum entry")
        listed.add(match[2])
        path = upload / match[2]
        if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != match[1]:
            raise ValueError("Upload checksum mismatch: " + match[2])
    if {path.name for path in entries} != listed | {"SHA256SUMS", "SHA256SUMS.sig"}:
        raise ValueError("Unexpected or missing upload files")
    for name in ("seqlinux.db", "seqlinux.db.sig", "seqlinux.files", "seqlinux.files.sig", "manifest.json"):
        if name not in listed:
            raise ValueError("Missing repository metadata: " + name)
    manifest = json.loads((upload / "manifest.json").read_text())
    if manifest.get("schema") != 1:
        raise ValueError("Unsupported manifest schema")
    root = root.resolve()
    releases = root / "releases"
    if releases.is_symlink():
        raise ValueError("Release directory must not be a symlink")
    destination = releases / release
    existing = destination.exists()
    if existing:
        if destination.is_symlink() or not destination.is_dir():
            raise ValueError("Release path is not a regular directory")
        if {p.name for p in destination.iterdir()} != {p.name for p in entries}:
            raise ValueError("Existing release differs; use a new release name")
        for path in destination.iterdir():
            if path.is_symlink() or not path.is_file() or path.read_bytes() != (upload / path.name).read_bytes():
                raise ValueError("Existing release differs; never overwrite a published snapshot")
    link = root / channel
    if link.exists() and not link.is_symlink():
        raise ValueError("Channel path exists but is not a managed symlink")
    # Verify retained packages before changing a channel. An old package with the
    # same filename must also have the same bytes in the new snapshot.
    if link.is_symlink():
        old = link.resolve()
        if old.parent != releases:
            raise ValueError("Channel points outside releases")
        for archive in old.glob("*.pkg.tar.zst"):
            new = upload / archive.name
            if not new.is_file() or hashlib.sha256(new.read_bytes()).digest() != hashlib.sha256(archive.read_bytes()).digest():
                raise ValueError("Retain all previous packages with publish.py --previous: " + archive.name)
    releases.mkdir(parents=True, exist_ok=True)
    if not existing:
        shutil.copytree(upload, destination)
        # Recheck after copying: an incomplete/concurrently edited upload must
        # not become the active channel between initial verification and copy.
        for name in listed:
            if (destination / name).read_bytes() != (upload / name).read_bytes():
                raise ValueError("Upload changed during activation; channel left unchanged")
        subprocess.run(["gpgv", "--keyring", str(keyring.resolve()),
                        str(destination / "SHA256SUMS.sig"), str(destination / "SHA256SUMS")], check=True)
        for line in (destination / "SHA256SUMS").read_text().splitlines():
            checksum, name = line.split("  ", 1)
            if hashlib.sha256((destination / name).read_bytes()).hexdigest() != checksum:
                raise ValueError("Copied snapshot checksum mismatch; channel left unchanged")
        for path in destination.iterdir():
            path.chmod(0o644)
        destination.chmod(0o755)
    temporary = root / (".activate-" + release + "-" + channel)
    temporary.symlink_to("releases/" + release)
    os.replace(temporary, link)
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("upload", type=Path)
    parser.add_argument("release")
    parser.add_argument("--root", type=Path, default=Path("/srv/seqlinux-repo"))
    parser.add_argument("--keyring", type=Path, required=True, help="Pinned keyring OUTSIDE the web root")
    parser.add_argument("--channel", choices=("stable", "testing"), default="testing")
    args = parser.parse_args()
    try:
        print(activate(args.root, args.upload, args.release, args.keyring, args.channel))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + "\n")
