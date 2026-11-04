#!/usr/bin/python3
"""Interactive system-update menu and isolated SeqLinux component updates."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

PACMAN = "/usr/bin/pacman"
PACMAN_CONF = "/usr/bin/pacman-conf"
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
    if "seqshell" not in installed:
        raise ValueError("SeqShell is not installed as a pacman package.\n"
                         "Local QML copies must be migrated first; no files were changed.")
    config = seq_config(read_command([PACMAN_CONF]))
    targets = ["seqlinux/" + name for name in SEQ_PACKAGES if name in installed]
    print("SeqLinux components: " + ", ".join(target.split("/", 1)[1] for target in targets), flush=True)
    print("Only the SeqLinux repository is refreshed. Pacman asks for confirmation.", flush=True)
    with tempfile.TemporaryDirectory(prefix="seq-update-") as directory:
        path = Path(directory) / "pacman.conf"
        path.write_text(config)
        path.chmod(0o600)
        code = privileged(["--config", str(path), "-Sy", "--needed", *targets])
    if code:
        print("SeqLinux component update failed. If a system dependency is missing or too old, run a full system update first.\n"
              "No automatic full upgrade or dependency-check bypass was attempted.", file=sys.stderr)
    return code


def kernel_update():
    kernels = set()
    for path in Path("/usr/lib/modules").glob("*/pkgbase"):
        name = path.read_text().strip()
        if re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9+_.-]*", name):
            kernels.add(name)
    print("Installed kernels: " + (", ".join(sorted(kernels)) or "not detected"))
    print("Kernel-only upgrades can mismatch system libraries/drivers on Arch.\n"
          "This option offers a complete system upgrade, including installed kernels.")
    if input("Continue with the complete system upgrade? [y/N] ").strip().lower() not in ("y", "yes"):
        return 0
    return privileged(["-Syu"])


def menu():
    while True:
        print("\nSeqLinux Updates\n"
              "  1. Everything (full system upgrade)\n"
              "  2. SeqShell and installed SeqLinux components only\n"
              "  3. Kernels (safe full-upgrade option)\n"
              "  4. List available updates (cached information)\n"
              "  0. Exit")
        choice = input("What would you like to update? ").strip()
        if choice == "0":
            return 0
        if choice == "1":
            return privileged(["-Syu"])
        if choice == "2":
            return seq_update()
        if choice == "3":
            return kernel_update()
        if choice == "4":
            result = subprocess.run([PACMAN, "-Qu"])
            if result.returncode not in (0, 1):
                return result.returncode
            if result.returncode == 1:
                print("No updates in cached databases. Repositories were not refreshed.")
        else:
            print("Choose 0, 1, 2, 3 or 4.")


def main(arguments=None):
    arguments = sys.argv[1:] if arguments is None else arguments
    if arguments in (["--help"], ["-h"]):
        print("Update: open the update menu (update is also accepted).\nChoose full system, SeqLinux components, kernels or cached updates.\n"
              "Pacman asks for confirmation. No AUR/Flatpak updates. No automatic repository setup or migration.")
        return 0
    if arguments:
        print("Unsupported arguments. Use --help.", file=sys.stderr)
        return 2
    try:
        return menu()
    except (EOFError, KeyboardInterrupt):
        print("\nCancelled.")
        return 130
    except (ValueError, OSError) as error:
        print(str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
