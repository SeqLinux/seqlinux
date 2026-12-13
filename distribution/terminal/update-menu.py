#!/usr/bin/python3
"""Interactive system-update menu and isolated SeqLinux component updates."""
from datetime import datetime
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit

PACMAN = "/usr/bin/pacman"
PACMAN_CONF = "/usr/bin/pacman-conf"
VERCMP = "/usr/bin/vercmp"
SUDO = "/usr/bin/sudo"
SEQ_PACKAGES = ("seqshell", "seqlinux-keyring", "seqlinux-branding", "seqlinux-terminal")


def privileged(arguments):
    # Elevate the package manager, not this user-owned program.
    prefix = [] if os.geteuid() == 0 else [SUDO]
    return subprocess.run(prefix + [PACMAN, *arguments]).returncode


def read_command(arguments):
    result = subprocess.run(arguments, capture_output=True, text=True)
    if result.returncode:
        raise ValueError(result.stderr.strip() or "Could not read package information")
    return result.stdout


def seq_config(resolved):
    """Preserve resolved options, but exclude all non-SeqLinux repositories."""
    sections = {}
    current = None
    for line in resolved.splitlines():
        match = re.fullmatch(r"\[([^\]]+)\]", line.strip())
        if match:
            current = match[1]
            if current in sections:
                raise ValueError("Duplicate repository section")
            sections[current] = []
        elif current is not None:
            sections[current].append(line)
    if "options" not in sections or "seqlinux" not in sections:
        raise ValueError("The SeqLinux repository is not configured. No changes made.")
    options, repository = sections["options"], sections["seqlinux"]
    if not any(re.match(r"\s*Server\s*=", line) for line in repository):
        raise ValueError("The SeqLinux repository has no server")
    if any(re.match(r"\s*Include\s*=", line) for line in options + repository):
        raise ValueError("Expected fully resolved pacman configuration")
    repository = [line for line in repository if not re.match(r"\s*SigLevel\s*=", line)]
    return "[options]\n" + "\n".join(options) + "\n[seqlinux]\n" + "\n".join(repository) + "\nSigLevel = Required TrustedOnly\n"


def seq_update():
    installed = set(read_command([PACMAN, "-Qq"]).splitlines())
    if not installed.intersection(SEQ_PACKAGES):
        print("No SeqLinux packages are installed.")
        return 0
    config = seq_config(read_command([PACMAN_CONF]))
    print("Updating installed packages from the SeqLinux repository only.", flush=True)
    with tempfile.TemporaryDirectory(prefix="seq-update-") as directory:
        path = Path(directory) / "pacman.conf"
        path.write_text(config)
        path.chmod(0o600)
        code = privileged(["--config", str(path), "-Syu"])
    if code:
        print("SeqLinux component update failed. If a system dependency is missing or too old, run a full system update first.\n"
              "No automatic full upgrade or dependency-check bypass was attempted.", file=sys.stderr)
    return code


def seq_status():
    installed = dict(line.split(maxsplit=1) for line in read_command([PACMAN, "-Q"]).splitlines())
    available = {}
    repositories = read_command([PACMAN_CONF, "--repo-list"]).splitlines()
    if "seqlinux" not in repositories:
        print("Channel: SeqLinux repository is not configured")
        print("Cached database: unavailable")
    else:
        servers = read_command([PACMAN_CONF, "--repo", "seqlinux", "Server"]).splitlines()
        channels = {urlsplit(server).path.rstrip("/").rsplit("/", 1)[-1].lower() for server in servers}
        channel = next(iter(channels)).title() if channels in ({"stable"}, {"testing"}) else "Custom"
        print(f"Channel: {channel}")
        db_path = Path(read_command([PACMAN_CONF, "DBPath"]).strip()) / "sync/seqlinux.db"
        try:
            timestamp = datetime.fromtimestamp(db_path.stat().st_mtime).astimezone()
        except FileNotFoundError:
            print("Cached database: unavailable (run a full system update to refresh it)")
        else:
            print(f"Cached database timestamp: {timestamp:%Y-%m-%d %H:%M:%S %z}")
            for line in read_command([PACMAN, "-Sl", "seqlinux"]).splitlines():
                _, name, version, *_ = line.split()
                available[name] = version

    print(f"\n{'Package':<23} {'Installed':<19} {'Available (cached)':<21} Status")
    for name in SEQ_PACKAGES:
        local_version = installed.get(name)
        cached_version = available.get(name)
        status = "—"
        if local_version and cached_version:
            comparison = int(read_command([VERCMP, local_version, cached_version]).strip())
            if comparison < 0:
                status = "↑ Update available"
            elif comparison == 0:
                status = "✓ Up to date"
            else:
                status = "Local version is newer"
        print(f"{name:<23} {local_version or 'Not installed':<19} {cached_version or '—':<21} {status}")
    return 0


def menu():
    while True:
        print("\nSeqLinux Updates\n"
              "  1. Everything (full system upgrade)\n"
              "  2. Installed SeqLinux packages only\n"
              "  3. System packages only (skip SeqLinux)\n"
              "  0. Exit")
        choice = input("What would you like to update? ").strip()
        if choice == "0":
            return 0
        if choice == "1":
            return privileged(["-Syu"])
        if choice == "2":
            return seq_update()
        if choice == "3":
            return privileged(["-Syu", "--ignore", ",".join(SEQ_PACKAGES)])
        print("Choose 0, 1, 2 or 3.")


def main(arguments=None):
    arguments = sys.argv[1:] if arguments is None else arguments
    if arguments in (["--help"], ["-h"]):
        print("Update: open the update menu (update is also accepted).\n"
              "Use --status (or --Status) to show SeqLinux package versions from the local cache.\n"
              "Choose everything, installed SeqLinux packages only, or system packages only.\n"
              "Pacman asks for confirmation. No AUR/Flatpak updates. No automatic repository setup or migration.")
        return 0
    try:
        if arguments in (["--status"], ["--Status"]):
            return seq_status()
        if arguments:
            print("Unsupported arguments. Use --help.", file=sys.stderr)
            return 2
        return menu()
    except (EOFError, KeyboardInterrupt):
        print("\nCancelled.")
        return 130
    except (ValueError, OSError) as error:
        print(str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
