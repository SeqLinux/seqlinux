"""Privileged ISO job. The guards must pass before any modifying operation."""
import fcntl
import json
import os
from pathlib import Path
import resource
import re
import signal
import subprocess
import tempfile

from host import command, inspect, trusted_tree, verify_target_block, IMAGE_MARKER, IMAGE_CONTRACT
from policy import Refused, archinstall_config, validate_choices, confirm_erasure
from provision import account, apply_defaults, verify_boot, verify_permissions, within, verify_target_mounts, write
from partitioning import plan
from bootloaders import finalize
from lvm_storage import deactivate
import free_space
import graphics
import windows_boot
import repository
import legacy_driver

TARGET = Path("/mnt/seq-install")
PAYLOAD = Path("/usr/share/seqlinux/installer-defaults")
DATA = Path("/usr/share/seq-installer/data")


def catalogue_ids(name):
    return {item["id"] for item in json.loads((DATA / name).read_text().split("var entries = ", 1)[1])}


def checked(arguments, log, timeout=300, **kwargs):
    with subprocess.Popen(arguments, stdout=log, stderr=log, start_new_session=True, umask=0o022,
                          env={"PATH": "/usr/bin", "LC_ALL": "C.UTF-8", "HOME": "/root"}, **kwargs) as process:
        try:
            code = process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(timeout=30)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
            raise Refused(f"{Path(arguments[0]).name} timed out. Its process group was stopped; inspect the log.")
        if code:
            raise Refused(f"{Path(arguments[0]).name} failed (exit {code}). See the installation log.")


def validate_account(username):
    """Ask shadow itself in a disposable prefix, before touching the target disk."""
    with tempfile.TemporaryDirectory(prefix="seq-user-check-", dir="/run") as temporary:
        prefix = Path(temporary)
        (prefix / "etc/default").mkdir(parents=True)
        for name in ("passwd", "group", "shadow", "gshadow", "login.defs"):
            (prefix / "etc" / name).write_bytes((Path("/etc") / name).read_bytes())
        result = command(["/usr/bin/useradd", "--prefix", temporary, "--no-create-home",
                          "--no-log-init", "--shell", "/bin/bash", "--", username])
        if result.returncode:
            # Shadow's error contains the account name but never its password.
            raise Refused("Linux account tool: " + result.stderr.strip())


def memory_json(name, value):
    descriptor = os.memfd_create(name, os.MFD_ALLOW_SEALING)
    os.write(descriptor, json.dumps(value).encode())
    os.lseek(descriptor, 0, os.SEEK_SET)
    fcntl.fcntl(descriptor, fcntl.F_ADD_SEALS,
                fcntl.F_SEAL_SEAL | fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_GROW | fcntl.F_SEAL_WRITE)
    return descriptor


def stop_target_keyring(target, log):
    # pacstrap leaves an agent with an open file on the target filesystem.
    # Shut down only that homedir's agents, never the live/user keyring agents.
    directory = within(target, "etc/pacman.d/gnupg")
    if directory.is_dir():
        checked(["/usr/bin/gpgconf", "--homedir", str(directory), "--kill", "all"], log)


def prepare_storage(disk, device_number, log):
    """Deactivate only consented, unused LVM; preserve physical identity checks."""
    if not disk.lvm:
        return
    deactivate(disk, checked, log)
    _, errors, disks = inspect()
    current = next((item for item in disks if item.path == disk.path), None)
    if (errors or current is None or current.mappings or current.lvm != disk.lvm
            or current.identity != disk.identity or current.physical_layout != disk.physical_layout
            or (current.size, current.sector, current.model, current.serial)
               != (disk.size, disk.sector, disk.model, disk.serial)
            or verify_target_block(current) != device_number):
        raise Refused("The target changed or LVM is still in use. No partition erasure was started.")


def install(request, emit):
    if os.geteuid() != 0:
        raise Refused("Administrative authorization is required.")
    # A private umask must not leak into pacstrap or new /etc and /usr parents.
    # Secrets use sealed memory; job-state directories/files get explicit modes.
    os.umask(0o022)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    environment, errors, disks = inspect()
    if errors:
        raise Refused("\n".join(errors))
    if not isinstance(request, dict) or set(request) != {"choices", "password"}:
        raise Refused("Invalid installation request.")
    choices = validate_choices(request["choices"], catalogue_ids("TimezoneCatalog.js"),
                               catalogue_ids("KeyboardCatalog.js"))
    disk = next((disk for disk in disks if disk.id == choices["diskId"]), None)
    if disk is None:
        raise Refused("The selected disk is no longer available. Refresh and confirm its identity again.")
    confirm_erasure(choices, disk)
    secret = request.pop("password")
    if not isinstance(secret, str) or not secret or "\x00" in secret:
        raise Refused("Enter a nonempty password without NUL characters.")
    trusted_tree(PAYLOAD)
    trusted_tree(DATA)
    marker = trusted_tree(IMAGE_MARKER)
    if marker.read_text().strip() != IMAGE_CONTRACT:
        raise Refused("Invalid installer image marker.")
    workspace = Path("/run/seq-installer")
    workspace.mkdir(mode=0o700, exist_ok=True)
    trusted_tree(workspace)
    with (workspace / "install.lock").open("a") as lock:
        os.fchmod(lock.fileno(), 0o600)
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise Refused("Another installation is already running.")
        if TARGET.exists() and (os.path.ismount(TARGET) or any(TARGET.iterdir())):
            raise Refused("The installation mount point is already in use.")
        validate_account(choices["username"])
        device_number = verify_target_block(disk)
        config = archinstall_config(choices, disk, environment.get("virtualization", "none"))
        layout = plan(choices["installationMode"], choices["partitions"], disk, choices.get("spaceId", ""))
        preserve = choices["installationMode"] == "preserve"
        gpu = environment["graphics"]
        config["packages"] = sorted(set(config["packages"] + graphics.packages(gpu)))
        windows = environment.get("windowsBoot", [])
        # A deliberately erased Windows ESP must not leave a stale menu entry.
        if not preserve:
            windows = [item for item in windows if not re.fullmatch(
                re.escape(disk.path) + ("p" if disk.path[-1].isdigit() else "") + r"[0-9]+", item["path"])]
        inspected_windows = environment.get("windowsBoot", [])
        firmware = windows_boot.firmware_entries(command)
        emit({"event": "stage", "stage": 0, "message": "Checking repositories and package availability…"})
        with (workspace / "install.log").open("w") as log:
            os.fchmod(log.fileno(), 0o600)
            # Reject tampering/missing offline components before any disk writes.
            repo_config = json.loads((PAYLOAD / "repository/config.json").read_text())
            try:
                repository.verify(PAYLOAD / "repository/release", PAYLOAD / "repository/seqlinux-release.asc",
                                  repo_config["fingerprint"])
            except (ValueError, OSError, subprocess.CalledProcessError) as error:
                # Verification errors contain public metadata only, never account secrets.
                print("Offline SeqLinux release verification failed:", str(error), file=log, flush=True)
                if isinstance(error, subprocess.CalledProcessError) and error.stderr:
                    log.write(error.stderr.decode(errors="replace"))
                raise Refused("The ISO's signed SeqLinux packages could not be verified. No disk writes started.") from error
            if preserve:
                saved_table = workspace / "partition-table-before.json"
                saved_table.write_text(disk.storage + "\n")
                saved_table.chmod(0o600)
            if gpu["driver"] == "nvidia-580xx":
                try:
                    legacy_driver.verify()
                except (ValueError, OSError, subprocess.CalledProcessError) as error:
                    raise Refused("The signed NVIDIA 580xx repository could not be verified. No disk writes started.") from error
            checked(["/usr/bin/pacman", "-Sy", "--noconfirm"], log)
            checked(["/usr/bin/pacman", "-Sp", "--noconfirm", *config["packages"]], log)
            # Hash only inside the authorized worker. No plaintext file or argv.
            from archinstall.lib.crypt import crypt_yescrypt
            password_hash = crypt_yescrypt(secret)
            del secret
            if not password_hash.startswith("$y$"):
                raise Refused("Password hashing failed.")
            creds = {"users": [{"username": choices["username"], "sudo": True,
                                "groups": [], "enc_password": password_hash}]}
            del password_hash
            config_fd = memory_json("seq-install-config", config)
            creds_fd = memory_json("seq-install-credentials", creds)
            creds.clear()
            try:
                # Repeat all live/disk checks immediately before launching writes.
                fresh_environment, fresh_errors, fresh_disks = inspect()
                if fresh_errors or not any(item.id == disk.id for item in fresh_disks):
                    raise Refused("The environment or selected disk changed during preflight.")
                if verify_target_block(disk) != device_number:
                    raise Refused("The disk node was replaced during preflight.")
                if (fresh_environment.get("graphics") != gpu
                        or fresh_environment.get("windowsBoot", []) != inspected_windows):
                    raise Refused("Graphics devices or Windows boot devices changed during preflight.")
                if not preserve:
                    prepare_storage(disk, device_number, log)
                emit({"event": "stage", "stage": 1,
                      "message": "Installing packages, account and UEFI bootloader. This can take several minutes…"})
                checked(["/usr/bin/archinstall", "--silent", "--skip-version-check", "--skip-wifi-check",
                         "--plugin", "/usr/share/seq-installer/engine/cache_plugin.py",
                         "--config", f"/proc/self/fd/{config_fd}", "--creds", f"/proc/self/fd/{creds_fd}",
                         "--mountpoint", str(TARGET)], log, timeout=14400,
                        pass_fds=(config_fd, creds_fd), stdin=subprocess.DEVNULL)
            finally:
                os.close(config_fd)
                os.close(creds_fd)
            # Exit code alone is insufficient: some guided validation paths return 0.
            verify_target_mounts(TARGET, disk, layout, command)
            if preserve:
                free_space.verify_preserved(disk, layout, command)
            account(TARGET, choices["username"])
            if gpu["driver"] == "nvidia-580xx":
                legacy_driver.install_target(TARGET, checked, log)
            emit({"event": "stage", "stage": 2, "message": "Applying SeqLinux system defaults…"})
            repository.install(TARGET, PAYLOAD, choices["desktop"], checked, log)
            apply_defaults(TARGET, PAYLOAD, choices)
            display_manager = "sddm" in config["services"]
            if "gnome-session" in config["packages"]:
                checked(["/usr/bin/arch-chroot", str(TARGET), "glib-compile-schemas",
                         "/usr/share/glib-2.0/schemas"], log)
            graphics.configure(TARGET, gpu, write)
            if choices["bootloader"] == "grub":
                windows_boot.configure(TARGET, windows, write)
            checked(["/usr/bin/arch-chroot", str(TARGET), "visudo", "-c"], log)
            checked(["/usr/bin/arch-chroot", str(TARGET), "mkinitcpio", "-P"], log)
            if gpu["driver"] == "nvidia-580xx":
                legacy_driver.verify_target(TARGET, command)
            finalize(TARGET, choices["bootloader"], checked, log)
            emit({"event": "stage", "stage": 3, "message": "Verifying the installed system…"})
            verify_boot(TARGET, choices["bootloader"])
            if choices["bootloader"] == "grub":
                windows_boot.verify_menu(TARGET, windows)
            windows_boot.verify_firmware(firmware, command)
            verify_permissions(TARGET)
            required_services = ["NetworkManager"] + (["sddm"] if display_manager else [])
            for service in required_services:
                checked(["/usr/bin/arch-chroot", str(TARGET), "systemctl", "is-enabled", service], log)
            stop_target_keyring(TARGET, log)
            checked(["/usr/bin/sync"], log)
            checked(["/usr/bin/umount", "--recursive", str(TARGET)], log)
            emit({"event": "finished", "message": "SeqLinux installation completed. Remove the installation media before restarting."})
