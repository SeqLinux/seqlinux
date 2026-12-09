"""Verify the offline release and install pacman-owned components on a fresh target."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


from policy import desktop_profiles


COMPONENTS = ("seqshell", "seqlinux-branding", "seqlinux-terminal", "seqlinux-keyring")


def regular(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError("Expected a regular repository file: " + str(path))
    return path


def verify(snapshot, public, fingerprint):
    """Trust only the public key pinned in the ISO source, not a downloaded key."""
    if not re.fullmatch(r"[A-F0-9]{40}", fingerprint):
        raise ValueError("A full primary fingerprint is required")
    raw = regular(public).read_bytes()
    if b"PRIVATE KEY" in raw or b"PUBLIC KEY BLOCK" not in raw:
        raise ValueError("Only a public release key may enter the ISO")
    with tempfile.TemporaryDirectory(prefix="seq-release-verify-") as temporary:
        arguments = ["gpg", "--homedir", temporary, "--batch"]
        shown = subprocess.run(arguments + ["--with-colons", "--import-options", "show-only", "--import"],
                               input=raw, check=True, capture_output=True).stdout.decode()
        # Every primary must be followed by its fingerprint; subkeys are separate.
        lines = shown.splitlines()
        primaries = [lines[i + 1].split(":")[9] for i, line in enumerate(lines)
                     if line.startswith("pub:")]
        if primaries != [fingerprint]:
            raise ValueError("The ISO public key does not match the pinned release identity")
        keyring = Path(temporary) / "release.gpg"
        keyring.write_bytes(subprocess.run(arguments + ["--dearmor"], input=raw,
                                          check=True, capture_output=True).stdout)

        def signature(name):
            subprocess.run(["gpgv", "--homedir", temporary, "--keyring", str(keyring),
                            str(regular(snapshot / (name + ".sig"))), str(regular(snapshot / name))],
                           check=True, capture_output=True)

        signature("SHA256SUMS")
        checksums = {}
        for line in (snapshot / "SHA256SUMS").read_text().splitlines():
            match = re.fullmatch(r"([a-f0-9]{64})  ([A-Za-z0-9._+-]+)", line)
            if not match or match[2] in checksums:
                raise ValueError("Invalid signed checksum manifest")
            checksums[match[2]] = match[1]

        def digest(name):
            if hashlib.sha256(regular(snapshot / name).read_bytes()).hexdigest() != checksums.get(name):
                raise ValueError("Signed release checksum mismatch: " + name)

        for name in checksums:
            digest(name)
        digest("manifest.json")
        manifest = json.loads((snapshot / "manifest.json").read_text())
        if manifest.get("schema") != 1 or manifest.get("keyFingerprint") != fingerprint:
            raise ValueError("Unexpected release manifest identity")
        result = {}
        for name in manifest["packages"]:
            match = re.fullmatch(r"(seqshell|seqlinux-branding|seqlinux-terminal|seqlinux-keyring)-"
                                 r"[A-Za-z0-9.+_]+-[0-9]+-any\.pkg\.tar\.zst", name)
            if not match or match[1] in result:
                raise ValueError("Unexpected or duplicate ISO component archive")
            digest(name)
            digest(name + ".sig")
            signature(name)
            result[match[1]] = snapshot / name
        if set(result) != set(COMPONENTS):
            raise ValueError("The ISO requires all four signed SeqLinux packages")
        return result


def install(root, payload, desktop, checked, log):
    """Called only on the verified, freshly installed target, before user defaults."""
    config = json.loads((payload / "repository/config.json").read_text())
    archives = verify(payload / "repository/release", payload / "repository/seqlinux-release.asc",
                      config["fingerprint"])
    profiles = desktop_profiles(desktop)
    names = ["seqlinux-keyring"]
    if profiles:
        names += ["seqlinux-branding", "seqlinux-terminal"]
    if "seq" in profiles:
        names.append("seqshell")
    cache = root / "var/cache/pacman/pkg"
    cache.mkdir(parents=True, exist_ok=True)
    for name in names:
        archive = archives[name]
        for source in (archive, archive.with_name(archive.name + ".sig")):
            destination = cache / source.name
            if destination.is_symlink():
                raise ValueError("Unexpected package cache symlink")
            shutil.copyfile(source, destination)
    # Use the live ArchISO keyring (including the pinned Seq key) for this initial
    # transaction. Pacman's scriptlets run inside the target root, not the live OS.
    checked(["/usr/bin/pacman", "--root", str(root), "--gpgdir", "/etc/pacman.d/gnupg",
             "-U", "--noconfirm", *[str(cache / archives[name].name) for name in names]], log)
    checked(["/usr/bin/arch-chroot", str(root), "pacman-key", "--populate", "archlinux", "seqlinux"], log)
    # Install from the verified bundled snapshot before enabling updates.
    destination = root / "etc/pacman.d/seqlinux.conf"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text("# SeqLinux signed packages.\n"
                           "[seqlinux]\nSigLevel = Required TrustedOnly\nServer = " + config["server"] + "\n")
    pacman = root / "etc/pacman.conf"
    text = pacman.read_text()
    include = "Include = /etc/pacman.d/seqlinux.conf"
    if include not in text.splitlines():
        pacman.write_text(text.rstrip() + "\n\n" + include + "\n")
    checked(["/usr/bin/arch-chroot", str(root), "pacman", "-Qk", *names], log)
