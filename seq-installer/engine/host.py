"""Read-only host inspection. Never imports archinstall's device handler here."""
import importlib.metadata
import hashlib
import json
import os
from pathlib import Path
import platform
import stat
import subprocess

from policy import Disk, Refused, eligible_disk, environment_errors, walk_devices
import lvm_storage
from dataclasses import replace
import free_space
import graphics
import windows_boot

LIVE_MEDIA = "/run/archiso/bootmnt"
IMAGE_MARKER = Path("/etc/seq-installer/image")
IMAGE_CONTRACT = "SeqLinux installer UEFI v2"


def command(arguments, timeout=15):
    return subprocess.run(arguments, capture_output=True, text=True, timeout=timeout, check=False,
                          env={"PATH": "/usr/bin", "LC_ALL": "C.UTF-8"})


def trusted_tree(path):
    resolved = path.resolve(strict=True)
    for candidate in (resolved, *resolved.parents):
        info = candidate.stat()
        if info.st_uid != 0 or info.st_mode & (stat.S_IWGRP | stat.S_IWOTH):
            raise Refused("The privileged installer must be installed as a root-owned, non-writable package.")
    return resolved


def facts():
    try:
        version = importlib.metadata.version("archinstall")
    except importlib.metadata.PackageNotFoundError:
        version = ""
    detection = command(["/usr/bin/systemd-detect-virt", "--vm"])
    cmdline = Path("/proc/cmdline").read_text().split()
    live = ("seq.installer=install" in cmdline and "archisobasedir=seq" in cmdline
            and Path("/run/archiso/bootmnt/seq/x86_64/airootfs.sfs").is_file())
    if live:
        try:
            live = trusted_tree(IMAGE_MARKER).read_text().strip() == IMAGE_CONTRACT
        except (OSError, Refused):
            live = False
    secure_boot = False
    try:
        for variable in Path("/sys/firmware/efi/efivars").glob("SecureBoot-*"):
            data = variable.read_bytes()
            secure_boot = bool(data[4]) if len(data) == 5 else None
    except OSError:
        secure_boot = None
    try:
        gpu, gpu_error = graphics.detect(), ""
    except (OSError, Refused) as error:
        gpu, gpu_error = {}, str(error)
    return {"archinstall": version, "virtualization": detection.stdout.strip(),
            "graphics": gpu, "graphicsError": gpu_error,
            "architecture": platform.machine(), "secureBoot": secure_boot,
            "uefi": Path("/sys/firmware/efi").is_dir(), "live": live,
            "copyToRam": Path("/run/archiso/copytoram/airootfs.sfs").is_file()}


def protected_devices(nodes):
    """Require an identified installer source and include active swap devices.

    lsblk's dependency tree propagates these IDs to all backing physical disks,
    including Ventoy/device-mapper media. Missing source information fails closed.
    """
    result = command(["/usr/bin/findmnt", "--json", "--mountpoint", LIVE_MEDIA,
                      "--output", "MAJ:MIN"])
    records = json.loads(result.stdout or "{}").get("filesystems", [])
    known = {item.get("maj:min") for node in nodes for item in walk_devices(node)}
    if result.returncode or len(records) != 1 or records[0].get("maj:min") not in known:
        raise Refused("Cannot identify the installer boot device. No disks will be offered.")
    protected = {records[0]["maj:min"]}
    result = command(["/usr/bin/swapon", "--show", "--noheadings", "--raw", "--output", "NAME"])
    if result.returncode:
        raise Refused("Cannot check active swap devices.")
    for name in result.stdout.splitlines():
        info = Path(name).stat()
        # For swap files, protect their filesystem's disk as well.
        number = info.st_rdev if stat.S_ISBLK(info.st_mode) else info.st_dev
        protected.add(f"{os.major(number)}:{os.minor(number)}")
    return protected


def has_holders(node, mappings=()):
    """Exclude busy block devices even when a holder has no mounted filesystem."""
    allowed = {item.get("kname", "").rsplit("/", 1)[-1]
               for item in walk_devices(node) if item.get("path") in mappings}
    for item in walk_devices(node):
        name = item.get("kname", "").rsplit("/", 1)[-1]
        holders = Path("/sys/class/block") / name / "holders"
        if not holders.is_dir() or any(holder.name not in allowed for holder in holders.iterdir()):
            return True
    return False


def disk_layout(node, physical_only=False):
    """Fingerprint recognized metadata so stale confirmations cannot erase a new layout."""
    fields = ("path", "size", "type", "fstype", "pttype", "uuid", "partuuid", "maj:min")
    records = sorted(({key: item.get(key) for key in fields} for item in walk_devices(node)
                      if not physical_only or item.get("type") in ("disk", "part")),
                     key=lambda item: item["path"])
    return hashlib.sha256(json.dumps(records, sort_keys=True).encode()).hexdigest()


def inspect():
    environment = facts()
    errors = environment_errors(environment)
    disks = []
    if not errors:
        # JSON is flat unless NAME is selected or --tree is explicit. Never
        # rely on presentation defaults for parent/child safety decisions.
        result = command(["/usr/bin/lsblk", "--json", "--tree", "--bytes", "--paths", "--output",
                          "PATH,KNAME,TYPE,SIZE,LOG-SEC,MAJ:MIN,MODEL,SERIAL,RO,RM,TRAN,FSTYPE,PTTYPE,MOUNTPOINTS,UUID,PARTUUID,PARTTYPE"])
        if result.returncode:
            errors.append("Cannot inspect disks: " + result.stderr.strip())
        else:
            nodes = json.loads(result.stdout).get("blockdevices", [])
            try:
                protected = protected_devices(nodes)
            except (OSError, ValueError, Refused) as error:
                return environment, [str(error)], []
            try:
                environment["windowsBoot"] = windows_boot.discover(nodes, command)
            except (OSError, ValueError, Refused) as error:
                return environment, ["Windows EFI inspection failed: " + str(error)], []
            lvm_data, lvm_error = None, ""
            if any(item.get("fstype") == "LVM2_member" for node in nodes for item in walk_devices(node)):
                try:
                    lvm_data = lvm_storage.inventory(command)
                except Refused as error:
                    lvm_error = str(error)
            excluded = []
            for node in nodes:
                name = node.get("kname", "").rsplit("/", 1)[-1]
                sys_path = str((Path("/sys/class/block") / name).resolve())
                groups, mappings = (), ()
                try:
                    if any(item.get("fstype") == "LVM2_member" for item in walk_devices(node)):
                        if lvm_error:
                            raise Refused(lvm_error)
                        groups = lvm_storage.groups_for_disk(node, lvm_data)
                        mappings = lvm_storage.verified_mappings(node, groups)
                except Refused as error:
                    excluded.append(node["path"] + ": " + str(error))
                    continue
                pv_paths = {path for group in groups for path, _ in group.pvs}
                if eligible_disk(node, sys_path, protected, pv_paths, mappings) and not has_holders(node, mappings):
                    # diskseq changes on hot-unplug/replug, even if a new disk
                    # reuses the same device number, geometry and missing serial.
                    sequence = (Path("/sys/class/block") / name / "diskseq").read_text().strip()
                    disk = Disk(node["path"], node["size"], node["log-sec"],
                                      node["maj:min"] + ":" + sys_path + ":" + sequence,
                                      (node.get("model") or "Disk").strip(),
                                      (node.get("serial") or "").strip(), disk_layout(node),
                                      bool(node.get("children") or node.get("fstype") or node.get("pttype")),
                                      groups, mappings, disk_layout(node, physical_only=True))
                    try:
                        if groups or mappings:
                            raise Refused("Preserving partitions does not deactivate LVM.")
                        storage = free_space.canonical(free_space.inspect_table(disk, command))
                        disk = replace(disk, storage=storage)
                    except Refused as error:
                        disk = replace(disk, preserve_reason=str(error))
                    disks.append(disk)
                elif node.get("type") == "disk":
                    excluded.append(node["path"] + ": Boot media, disk in use, unsupported geometry or multi-disk storage.")
            environment["excludedDisks"] = excluded
    if not errors and not disks:
        errors.append("No available disk (minimum 32 GiB, 512/4096-byte sectors). Boot media, mounted disks and multi-disk storage are protected."
                      + "\n" + "\n".join(environment.get("excludedDisks", [])))
    return environment, errors, disks


def verify_target_block(disk):
    """Read-only identity/signature check; erasure is done only by archinstall."""
    info = Path(disk.path).stat()
    if not stat.S_ISBLK(info.st_mode):
        raise Refused("The selected target is not a block device.")
    result = command(["/usr/bin/wipefs", "--no-act", "--json", disk.path])
    if result.returncode:
        raise Refused("Cannot read the selected disk's filesystem signatures.")
    signatures = json.loads(result.stdout)
    return info.st_rdev, hashlib.sha256(json.dumps(signatures, sort_keys=True).encode()).hexdigest()
