"""Pinned, signed NVIDIA 580 repository for this local development ISO."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parent
CONFIG = SOURCE / "nvidia-580-release.json"
PUBLIC = SOURCE / "nvidia-580-development.pub"
NAME = "seqlinux-legacy-development"
LIVE = Path("/opt") / NAME


def metadata():
    value = json.loads(CONFIG.read_text())
    if (value.get("scope") != "local-development" or value.get("version") != "580.196.07"
            or not re.fullmatch(r"[A-F0-9]{40}", value.get("fingerprint", ""))):
        raise ValueError("Unexpected legacy driver release identity")
    packages = {f"{name}-580.196.07-1-x86_64.pkg.tar.zst"
                for name in ("nvidia-580xx-dkms", "nvidia-580xx-utils")}
    files = value["files"]
    allowed = packages | {name + ".sig" for name in packages}
    allowed |= {NAME + suffix for suffix in (".db", ".db.sig", ".db.tar.gz", ".db.tar.gz.sig",
                                            ".files", ".files.sig", ".files.tar.gz", ".files.tar.gz.sig")}
    required = packages | {name + ".sig" for name in packages} | {NAME + ".db", NAME + ".db.sig"}
    if not required <= set(files) <= allowed or any(not re.fullmatch(r"[a-f0-9]{64}", h) for h in files.values()):
        raise ValueError("Unexpected legacy driver repository files")
    return value


def verify(snapshot=LIVE):
    config = metadata()
    if set(path.name for path in snapshot.iterdir()) != set(config["files"]):
        raise ValueError("Legacy driver repository file list changed")
    for name, digest in config["files"].items():
        path = snapshot / name
        if path.is_symlink() or not path.is_file():
            raise ValueError("Invalid legacy driver repository member: " + name)
        with path.open("rb") as source:
            actual = hashlib.file_digest(source, "sha256").hexdigest()
        if actual != digest:
            raise ValueError("Legacy driver checksum mismatch: " + name)
    raw = PUBLIC.read_bytes()
    if b"PRIVATE KEY" in raw or b"PUBLIC KEY BLOCK" not in raw:
        raise ValueError("Only a public legacy driver signing key may be staged")
    with tempfile.TemporaryDirectory(prefix="seq-legacy-verify-") as temporary:
        args = ["gpg", "--homedir", temporary, "--batch"]
        shown = subprocess.run(args + ["--with-colons", "--import-options", "show-only", "--import"],
                               input=raw, capture_output=True, check=True).stdout.decode().splitlines()
        fingerprints = [shown[i + 1].split(":")[9] for i, line in enumerate(shown) if line.startswith("pub:")]
        if fingerprints != [config["fingerprint"]]:
            raise ValueError("Legacy signing key does not match the pinned fingerprint")
        keyring = Path(temporary) / "release.gpg"
        keyring.write_bytes(subprocess.run(args + ["--dearmor"], input=raw, capture_output=True, check=True).stdout)
        for name in config["files"]:
            if name.endswith(".sig"):
                subprocess.run(["gpgv", "--homedir", temporary, "--keyring", str(keyring),
                                str(snapshot / name), str(snapshot / name[:-4])], capture_output=True, check=True)
    return config


def repository_config(server):
    return f"\n[{NAME}]\nSigLevel = Required TrustedOnly\nServer = {server}\n"


def copy_keyring(root):
    config = metadata()
    destination = root / "usr/share/pacman/keyrings"
    destination.mkdir(parents=True, exist_ok=True)
    (destination / (NAME + ".gpg")).write_bytes(subprocess.run(
        ["gpg", "--batch", "--dearmor"], input=PUBLIC.read_bytes(), capture_output=True, check=True).stdout)
    (destination / (NAME + "-trusted")).write_text(config["fingerprint"] + ":6:\n")
    (destination / (NAME + "-revoked")).write_text("")


def stage(root, profile, snapshot):
    verify(snapshot)
    shutil.copytree(snapshot, root / LIVE.relative_to("/"))
    copy_keyring(root)
    build_conf = profile / "pacman.conf"
    build_conf.write_text(build_conf.read_text() + repository_config(snapshot.resolve().as_uri()))
    live_conf = root / "etc/pacman.conf"
    live_conf.write_text(live_conf.read_text() + repository_config(LIVE.as_uri()))
    package_list = profile / "packages.x86_64"
    packages = [p for p in package_list.read_text().splitlines() if p not in ("nvidia-open", "nvidia-utils")]
    packages += ["linux-headers", "nvidia-580xx-dkms=580.196.07-1", "nvidia-580xx-utils=580.196.07-1", "nvidia-prime"]
    package_list.write_text("\n".join(packages) + "\n")


def install_target(root, checked, log):
    from provision import within
    verify()
    destination = within(root, str(LIVE.relative_to("/")))
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(LIVE, destination)
    copy_keyring(root)
    checked(["/usr/bin/arch-chroot", str(root), "pacman-key", "--populate", NAME], log)
    pacman = within(root, "etc/pacman.conf")
    text = pacman.read_text()
    if f"[{NAME}]" not in text:
        pacman.write_text(text + repository_config(LIVE.as_uri()))


def verify_target(root, command):
    kernels = [path.name for path in (root / "usr/lib/modules").iterdir()
               if (path / "pkgbase").is_file() and (path / "pkgbase").read_text().strip() == "linux"]
    if len(kernels) != 1:
        raise ValueError("Cannot identify the installed Linux kernel for NVIDIA verification")
    for module in ("nvidia", "nvidia_drm", "nvidia_modeset", "nvidia_uvm"):
        result = command(["/usr/bin/arch-chroot", str(root), "modinfo", "-k", kernels[0], "-F", "version", module])
        if result.returncode or result.stdout.strip() != metadata()["version"]:
            raise ValueError("The NVIDIA 580 DKMS module is missing or has the wrong version: " + module)
