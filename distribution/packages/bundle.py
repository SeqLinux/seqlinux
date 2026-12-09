#!/usr/bin/env python3
"""Bundle only reviewed sources and unsigned component archives; never QA keys."""
import argparse
import hashlib
from pathlib import Path
import shutil
import tarfile

ROOT = Path(__file__).resolve().parents[2]


def bundle(destination, build):
    if destination.exists() or Path(str(destination) + ".tar.gz").exists():
        raise ValueError("Choose a new bundle output")
    packages = sorted(build.glob("*.pkg.tar.zst"))
    expected = ("seqshell-", "seqlinux-branding-", "seqlinux-terminal-")
    if len(packages) != 3 or any(not any(p.name.startswith(prefix) for p in packages) for prefix in expected):
        raise ValueError("Expected exactly the three unsigned component packages; no QA keyring")
    destination.mkdir(parents=True)
    binaries = destination / "packages"
    binaries.mkdir()
    for package in packages:
        if package.is_symlink():
            raise ValueError("Package must be a regular file")
        shutil.copyfile(package, binaries / package.name)
    frozen = destination / "build"
    frozen.mkdir()
    for name in ("PKGBUILD", "payload.tar.gz", "source-manifest.json"):
        shutil.copyfile(build / name, frozen / name)
    source = destination / "source"
    source.mkdir()
    for name in ("seqlinux", "seq-lock", "integration", "distribution", "seq-installer", "tests"):
        shutil.copytree(ROOT / name, source / name,
                        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "build", "CMakeFiles"))
    shutil.copyfile(ROOT / "CONTRIBUTING.md", source / "CONTRIBUTING.md")
    shutil.copyfile(ROOT / "distribution/packages/README.md", destination / "PACKAGE-REPOSITORY.md")
    (destination / "README.md").write_text(
        "# SeqLinux package bundle\n\n"
        "The component archives in this bundle are unsigned. Sign them with the project release key "
        "before configuring pacman to use the repository.\n\n"
        "- `packages/` contains the three component packages.\n"
        "- `build/` contains the PKGBUILD and source snapshot for rebuilding with makepkg.\n"
        "- `source/` contains the source code, publishing tools, and tests.\n"
        "- [Package repository guide](PACKAGE-REPOSITORY.md) covers the release keyring, publishing, and clients.\n"
        "- [QA report](QA.md) records the checks and known limits.\n\n"
        "From `source/`, publish using a separately built keyring package:\n\n"
        "```sh\n"
        "python3 distribution/packages/publish.py ../repo-r1 ../packages/*.pkg.tar.zst "
        "PATH_TO_KEYRING_PACKAGE --key FULL_FINGERPRINT\n"
        "```\n")
    return destination


def archive(destination):
    sums = "".join(hashlib.sha256(path.read_bytes()).hexdigest() + "  " + str(path.relative_to(destination)) + "\n"
                   for path in sorted(destination.rglob("*")) if path.is_file() and path.name != "SHA256SUMS")
    (destination / "SHA256SUMS").write_text(sums)
    target = Path(str(destination) + ".tar.gz")
    with tarfile.open(target, "w:gz") as output:
        output.add(destination, arcname=destination.name)
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--build", type=Path, required=True)
    args = parser.parse_args()
    print(bundle(args.destination, args.build))
    print("Add QA.md, then call archive() to finish the bundle.")
