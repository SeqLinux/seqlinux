#!/usr/bin/python3
"""Interactive system-update menu and isolated SeqLinux component updates."""
from datetime import datetime
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tarfile
import tempfile
from urllib.parse import urlsplit

PACMAN = "/usr/bin/pacman"
PACMAN_CONF = "/usr/bin/pacman-conf"
VERCMP = "/usr/bin/vercmp"
SUDO = "/usr/bin/sudo"
SEQ_PACKAGES = ("seqshell", "seqlinux-keyring", "seqlinux-branding", "seqlinux-terminal")
CHANNELS = {"1": "stable", "2": "testing"}
OFFICIAL_SERVERS = ("https://packages.seqlinux.workers.dev/", "https://packages.seqlinux.eu/")
OFFICIAL_CHANNEL_URL = re.compile(
    "(" + "|".join(map(re.escape, OFFICIAL_SERVERS)) + r")(stable|testing)/?")
RELEASE_KEYRING = "/usr/share/pacman/keyrings/seqlinux.gpg"
INSTALLED_SCRIPT = "/usr/share/seqlinux/terminal/update-menu.py"


def read_root_config(path):
    metadata = path.lstat()
    if not stat.S_ISREG(metadata.st_mode) or metadata.st_uid != 0:
        raise ValueError(f"Expected a regular root-owned {path}.")
    return metadata, path.read_bytes()


def set_channel(channel):
    if os.geteuid() != 0 or channel not in CHANNELS.values():
        raise ValueError("Invalid privileged channel change.")
    path = Path("/etc/pacman.conf")
    metadata, original = read_root_config(path)
    included = Path("/etc/pacman.d/seqlinux.conf")
    includes = [line.split("#", 1)[0].strip() for line in original.decode("utf-8").splitlines()]
    if any(re.fullmatch(r"Include\s*=\s*" + re.escape(str(included)), line) for line in includes):
        path = included
        metadata, original = read_root_config(path)
    lines = original.decode("utf-8").splitlines(keepends=True)
    headers = [i for i, line in enumerate(lines) if line.split("#", 1)[0].strip() == "[seqlinux]"]
    if len(headers) != 1:
        raise ValueError(f"Expected one [seqlinux] section in {path}.")
    start = headers[0] + 1
    end = next((i for i in range(start, len(lines)) if lines[i].lstrip().startswith("[")), len(lines))
    directives = [(i, lines[i].split("#", 1)[0].strip())
                  for i in range(start, end)
                  if re.match(r"\s*(?:Server|Include)\s*=", lines[i])]
    pattern = r"Server\s*=\s*" + OFFICIAL_CHANNEL_URL.pattern
    match = re.fullmatch(pattern, directives[0][1]) if len(directives) == 1 else None
    if not match:
        raise ValueError("Channel switching requires a single official Server in [seqlinux].")
    index = directives[0][0]
    directive, separator, comment = lines[index].partition("#")
    lines[index] = directive.replace(match[1] + match[2], match[1] + channel, 1) + separator + comment
    updated = "".join(lines).encode("utf-8")
    if updated != original:
        fd, name = tempfile.mkstemp(prefix=".pacman.conf.", dir=path.parent)
        try:
            with os.fdopen(fd, "wb") as stream:
                os.fchown(stream.fileno(), metadata.st_uid, metadata.st_gid)
                os.fchmod(stream.fileno(), stat.S_IMODE(metadata.st_mode))
                stream.write(updated)
                stream.flush()
                os.fsync(stream.fileno())
            if path.read_bytes() != original:
                raise ValueError(f"{path} changed during channel selection. Try again.")
            os.replace(name, path)
        finally:
            Path(name).unlink(missing_ok=True)
    print(f"SeqLinux channel: {channel.title()} ({path}).")
    return 0


def channel_menu():
    print("SeqLinux update channel\n  1. Stable\n  2. Testing\n  0. Exit")
    while True:
        choice = input("Choose an update channel: ").strip()
        if choice == "0":
            return 0
        if choice in CHANNELS:
            if os.geteuid() == 0:
                result = set_channel(CHANNELS[choice])
            else:
                result = subprocess.run([SUDO, "/usr/bin/python3", "-I", INSTALLED_SCRIPT,
                                         "_set-channel", CHANNELS[choice]]).returncode
            if result:
                return result
            if input("Refresh package databases and upgrade now? [y/N] ").strip().lower() in ("y", "yes"):
                return privileged(["-Syyu"])
            return 0
        print("Choose 0, 1 or 2.")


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


def fetch_live_versions(servers):
    """Fetch and verify the official catalog without changing pacman's database."""
    for server in servers:
        if not OFFICIAL_CHANNEL_URL.fullmatch(server):
            continue
        try:
            with tempfile.TemporaryDirectory(prefix="seq-status-") as directory:
                destination = Path(directory)
                for filename in ("seqlinux.db", "seqlinux.db.sig"):
                    subprocess.run(
                        ["/usr/bin/curl", "--disable", "--fail", "--silent", "--show-error",
                         "--proto", "=https", "--max-time", "5", "--max-filesize", str(4 * 1024**2),
                         "--output", str(destination / filename),
                         server.rstrip("/") + "/" + filename],
                        check=True, capture_output=True, timeout=6)
                subprocess.run(
                    ["/usr/bin/gpgv", "--homedir", directory, "--keyring", RELEASE_KEYRING,
                     destination / "seqlinux.db.sig", destination / "seqlinux.db"],
                    check=True, capture_output=True, timeout=5)
                versions = {}
                with tarfile.open(destination / "seqlinux.db", "r:*") as archive:
                    for entry in archive:
                        if not entry.isfile() or not entry.name.endswith("/desc"):
                            continue
                        if entry.size > 64 * 1024:
                            raise ValueError("Invalid package database entry")
                        fields = dict(block.split("\n", 1) for block in
                                      archive.extractfile(entry).read().decode().strip().split("\n\n"))
                        versions[fields["%NAME%"]] = fields["%VERSION%"]
                if versions:
                    return versions
        except (OSError, EOFError, ValueError, KeyError, tarfile.TarError, subprocess.SubprocessError):
            continue
    return None


def seq_status():
    installed = dict(line.split(maxsplit=1) for line in read_command([PACMAN, "-Q"]).splitlines())
    available = {}
    source = "unavailable"
    repositories = read_command([PACMAN_CONF, "--repo-list"]).splitlines()
    if "seqlinux" not in repositories:
        print("Channel: SeqLinux repository is not configured")
        print("Cached database: unavailable")
    else:
        servers = read_command([PACMAN_CONF, "--repo", "seqlinux", "Server"]).splitlines()
        channels = {urlsplit(server).path.rstrip("/").rsplit("/", 1)[-1].lower() for server in servers}
        channel = next(iter(channels)).title() if channels in ({"stable"}, {"testing"}) else "Custom"
        print(f"Channel: {channel}")
        live = fetch_live_versions(servers)
        if live is not None:
            available = live
            source = "live"
            print(f"Verified live database at: {datetime.now().astimezone():%Y-%m-%d %H:%M:%S %z}")
        else:
            print("Live database unavailable or unverified. The cache may reflect a previous channel.")
            db_path = Path(read_command([PACMAN_CONF, "DBPath"]).strip()) / "sync/seqlinux.db"
            try:
                timestamp = datetime.fromtimestamp(db_path.stat().st_mtime).astimezone()
                for line in read_command([PACMAN, "-Sl", "seqlinux"]).splitlines():
                    _, name, version, *_ = line.split()
                    available[name] = version
            except (OSError, ValueError):
                available.clear()
                print("Cached database: unavailable")
            else:
                source = "cached"
                print(f"Cached database timestamp: {timestamp:%Y-%m-%d %H:%M:%S %z}")

    heading = f"Available ({source})"
    print(f"\n{'Package':<23} {'Installed':<19} {heading:<23} Status")
    for name in SEQ_PACKAGES:
        local_version = installed.get(name)
        available_version = available.get(name)
        status = "—"
        if local_version and available_version:
            comparison = int(read_command([VERCMP, local_version, available_version]).strip())
            if comparison < 0:
                status = "↑ Update available"
            elif comparison == 0:
                status = "✓ Up to date"
            else:
                status = "Local version is newer"
        print(f"{name:<23} {local_version or 'Not installed':<19} {available_version or '—':<23} {status}")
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
              "Use --status (or --Status) to check live SeqLinux versions, with offline cache fallback.\n"
              "Use --channel to choose Stable or Testing and optionally upgrade immediately.\n"
              "Choose everything, installed SeqLinux packages only, or system packages only.\n"
              "Pacman asks for confirmation. No AUR/Flatpak updates. No automatic repository setup or migration.")
        return 0
    try:
        if len(arguments) == 2 and arguments[0] == "_set-channel":
            return set_channel(arguments[1])
        if arguments == ["--channel"]:
            return channel_menu()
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
