#!/usr/bin/env python3
"""Back up byte-identical unowned ISO files before their first pacman ownership."""
import argparse
from datetime import datetime, timezone
import io
import os
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import tarfile

PACKAGES = {"seqshell", "seqlinux-branding", "seqlinux-terminal"}


def legacy_defaults(root, contents, owner):
    """Prevent newly created users inheriting stale ISO copies over package defaults."""
    result = {}
    for name in ("seqlinux", "seq-lock"):
        relative = "etc/skel/.config/quickshell/" + name
        directory = root / relative
        if not directory.exists() and not directory.is_symlink():
            continue
        if directory.is_symlink() or not directory.is_dir() or not directory.resolve().is_relative_to(root.resolve()):
            raise ValueError("Review legacy skel QML manually: " + relative)
        prefix = "usr/share/quickshell/" + name + "/"
        expected = {path.removeprefix(prefix): value for path, value in contents.items() if path.startswith(prefix)}
        actual = {}
        for path in directory.rglob("*"):
            if path.is_symlink() or (not path.is_dir() and not path.is_file()):
                raise ValueError("Unexpected legacy skel entry: " + str(path))
            if path.is_file():
                if owner(path):
                    raise ValueError("Legacy skel entry already belongs to a package: " + str(path))
                actual[str(path.relative_to(directory))] = path.read_bytes()
        if not expected or actual != expected:
            raise ValueError("Modified legacy skel QML; review manually: " + relative)
        result[relative] = directory
    for name in ("seqshell.service", "seqshell-fallback.service"):
        relative = "etc/skel/.config/systemd/user/" + name
        path = root / relative
        if not path.exists() and not path.is_symlink():
            continue
        if path.is_symlink() or not path.is_file() or not path.parent.resolve().is_relative_to(root.resolve()) or owner(path):
            raise ValueError("Review legacy skel unit manually: " + relative)
        packaged = contents.get("usr/lib/systemd/user/" + name, b"")
        previous = packaged.replace(b"/usr/bin/seqshell-session", b"%h/.local/bin/seqshell-session")
        if not packaged or path.read_bytes() != previous:
            raise ValueError("Modified legacy skel unit; review manually: " + relative)
        result[relative] = path
    return result


def inspect(root, archives, owner):
    result = {}
    for archive in archives:
        # bsdtar supports .zst on stock Arch; Python's zstd support varies.
        unpacked = subprocess.run(["bsdtar", "-xOf", str(archive), ".PKGINFO"], check=True, capture_output=True, text=True).stdout
        name = next((line.split(" = ", 1)[1] for line in unpacked.splitlines() if line.startswith("pkgname = ")), "")
        if name not in PACKAGES:
            raise ValueError("Only the three SeqLinux component packages are accepted")
        raw = subprocess.run(["bsdtar", "-cf", "-", "@" + str(archive)], check=True, capture_output=True).stdout
        with tarfile.open(fileobj=io.BytesIO(raw), mode="r:") as packed:
            members = packed.getmembers()
            contents = {item.name: packed.extractfile(item).read() for item in members if item.isfile()}
        if len({item.name for item in members}) != len(members):
            raise ValueError("Duplicate archive entries")
        if name == "seqshell":
            result.update(legacy_defaults(root, contents, owner))
        for item in members:
            relative = item.name
            path = PurePosixPath(relative)
            if relative in (".PKGINFO", ".BUILDINFO", ".MTREE", ".INSTALL", ".CHANGELOG"):
                continue
            if path.is_absolute() or ".." in path.parts or path.parts[0] not in ("usr", "etc"):
                raise ValueError("Unexpected package path: " + relative)
            if item.isdir():
                continue
            target = root / relative
            if not target.parent.resolve().is_relative_to(root.resolve()):
                raise ValueError("Existing parent symlink escapes the target: " + relative)
            if not target.exists() and not target.is_symlink():
                continue
            if target.is_dir() and not target.is_symlink():
                raise ValueError("Expected a file, found a directory: " + relative)
            package_owner = owner(target)
            if package_owner:
                if package_owner != name:
                    raise ValueError("File belongs to another package: " + relative)
                continue
            if item.issym():
                if target.is_symlink() and target.readlink() == Path(item.linkname):
                    # Exact unowned compatibility link can be adopted as-is.
                    result[relative] = target
                    continue
                # The old ISO put full helper copies into skel. Accept only the
                # exact four reviewed compatibility paths, and only when the old
                # bytes equal the actual packaged /usr/bin executable.
                helper = path.name
                if (str(path.parent) != "etc/skel/.local/bin" or helper not in
                        ("seq-lock", "seq-render", "seqshell-session", "seqshell-session-guard")
                        or item.linkname != "/usr/bin/" + helper):
                    raise ValueError("Unreviewed compatibility link: " + relative)
                content = contents["usr/bin/" + helper]
            elif item.isfile():
                content = contents[relative]
            else:
                raise ValueError("Unexpected archive file type: " + relative)
            if target.is_symlink() or not target.is_file():
                raise ValueError("Refusing an unowned symlink/special file: " + relative)
            if target.read_bytes() != content:
                raise ValueError("Modified/unowned file; review manually, do not overwrite: " + relative)
            if relative in result:
                raise ValueError("Two packages claim the same existing file: " + relative)
            result[relative] = target
    return result


def adopt(root, archives, apply=False, owner=None):
    if owner is None:
        def owner(path):
            answer = subprocess.run(["pacman", "-Qqo", str(path)], capture_output=True, text=True)
            if answer.returncode not in (0, 1):
                raise ValueError("Cannot query package ownership")
            return answer.stdout.strip() if answer.returncode == 0 else ""
    files = inspect(root, archives, owner)
    if not apply or not files:
        return list(files)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
    backup = root / "var/backups/seqlinux" / ("package-adoption-" + stamp)
    if not backup.parent.resolve().is_relative_to(root.resolve()):
        raise ValueError("Backup path escapes root")
    backup.mkdir(parents=True, mode=0o700)
    moved = []
    try:
        for relative, path in files.items():
            saved = backup / relative
            saved.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(path), saved)
            moved.append((path, saved))
    except Exception:
        for path, saved in reversed(moved):
            shutil.move(str(saved), path)
        raise
    return str(backup)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packages", type=Path, nargs="+")
    parser.add_argument("--apply", action="store_true", help="Move exact matches to /var/backups/seqlinux; default is read-only")
    args = parser.parse_args()
    if args.apply and os.geteuid() != 0:
        parser.error("--apply requires administrator privileges")
    try:
        print(adopt(Path("/"), args.packages, args.apply))
        if args.apply:
            print("Now install the same verified packages with pacman. If installation fails, restore the backup before restarting applications.")
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + "\n")
