#!/usr/bin/env python3
"""Prepare a public-only keyring package after independently checking its fingerprint."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import subprocess


def prepare(destination, public, fingerprint):
    fingerprint = fingerprint.upper()
    if not re.fullmatch(r"(?:[0-9A-F]{40}|[0-9A-F]{64})", fingerprint):
        raise ValueError("Full fingerprint required")
    if destination.exists() or public.is_symlink() or not public.is_file():
        raise ValueError("Use a new destination and a regular exported public key")
    raw = public.read_bytes()
    if b"PRIVATE KEY" in raw or b"PUBLIC KEY BLOCK" not in raw:
        raise ValueError("Only an ASCII-armored public key export is accepted")
    shown = subprocess.run(["gpg", "--batch", "--with-colons", "--show-keys", str(public)],
                           check=True, capture_output=True, text=True).stdout.splitlines()
    primaries = []
    primary = False
    for line in shown:
        fields = line.split(":")
        if fields[0] == "pub":
            primary = True
        elif fields[0] == "sub":
            primary = False
        elif fields[0] == "fpr" and primary:
            primaries.append(fields[9])
            primary = False
    if primaries != [fingerprint]:
        raise ValueError("Expected exactly the independently verified primary public key")
    # Import/export in a disposable keyring strips non-public input packets.
    import tempfile
    with tempfile.TemporaryDirectory(prefix="seq-public-key-") as temporary:
        subprocess.run(["gpg", "--homedir", temporary, "--batch", "--import"], input=raw, check=True, capture_output=True)
        key = subprocess.run(["gpg", "--homedir", temporary, "--batch", "--export", fingerprint], check=True, capture_output=True).stdout
    destination.mkdir(parents=True)
    (destination / "seqlinux.gpg").write_bytes(key)
    (destination / "seqlinux-trusted").write_text(fingerprint + ":4:\n")
    (destination / "seqlinux-revoked").write_text("")
    here = Path(__file__).resolve().parent / "keyring"
    shutil.copyfile(here / "seqlinux-keyring.install", destination / "seqlinux-keyring.install")
    checksums = " ".join("'" + hashlib.sha256((destination / name).read_bytes()).hexdigest() + "'"
                         for name in ("seqlinux.gpg", "seqlinux-trusted", "seqlinux-revoked"))
    (destination / "PKGBUILD").write_text((here / "PKGBUILD.in").read_text().replace("@CHECKSUMS@", checksums))
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("public_key", type=Path)
    parser.add_argument("--fingerprint", required=True)
    args = parser.parse_args()
    try:
        print(prepare(args.destination, args.public_key, args.fingerprint))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + "\n")
