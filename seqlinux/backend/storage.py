"""Non-destructive disk browser. No partitioning, formatting or forced unmounts."""
import json
import os
from pathlib import Path
from common import run, ensure_auth_agent, launch_gui


def get() -> dict:
    tree = json.loads(run(["lsblk", "--json", "-b", "-o", "NAME,PATH,TYPE,SIZE,FSTYPE,MOUNTPOINTS,LABEL,UUID,MODEL,RM,RO"]))
    entries = []
    def visit(block, depth=0):
        mounts = [mount for mount in block.get("mountpoints", []) if mount]
        protected = any(mount == "/" or mount.startswith(("/boot", "/home", "/usr", "/var")) or mount == "[SWAP]" for mount in mounts)
        entry = {**block, "mountpoints": mounts, "depth": depth, "protected": protected,
                 "canMount": bool(block.get("fstype")) and not mounts and block.get("fstype") not in {"swap", "crypto_LUKS", "LVM2_member", "linux_raid_member"},
                 "canUnmount": bool(mounts) and not protected, "used": 0, "total": 0}
        if mounts and not protected or "/" in mounts:
            try:
                stat = os.statvfs(mounts[0])
                entry["total"] = stat.f_blocks * stat.f_frsize
                entry["used"] = (stat.f_blocks - stat.f_bfree) * stat.f_frsize
            except OSError:
                pass
        entries.append(entry)
        for child in block.get("children", []):
            visit(child, depth + 1)
    for block in tree["blockdevices"]:
        visit(block)
    return {"devices": entries}


def action(payload: dict, operation: str) -> None:
    entry = next((item for item in get()["devices"] if item["path"] == payload.get("path")), None)
    if not entry:
        raise ValueError("Block device is no longer available")
    if operation == "open":
        if not entry["mountpoints"] or entry["mountpoints"][0] == "[SWAP]":
            raise ValueError("Mount the filesystem first")
        launch_gui(["xdg-open", entry["mountpoints"][0]])
        return
    if operation not in {"mount", "unmount"} or not entry["canMount" if operation == "mount" else "canUnmount"]:
        raise ValueError("This operation is not allowed on a system or unavailable filesystem")
    ensure_auth_agent()
    run(["udisksctl", operation, "--block-device", entry["path"]], timeout=90)
