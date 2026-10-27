"""Read-only LVM ownership plans; no paths or commands come from the UI.

A complete VG may be replaced only when every PV belongs to the selected disk.
Mounted/swap/in-use checks remain in host.py. Activation is deliberately separate
from inspection, and never uses a VG name (names can collide across disks).
"""
from dataclasses import dataclass
import json
from pathlib import Path
import re

from policy import Refused, walk_devices

UUID = re.compile(r"[A-Za-z0-9]{6}(?:-[A-Za-z0-9]{4}){5}-[A-Za-z0-9]{6}")


@dataclass(frozen=True)
class Group:
    uuid: str
    sequence: str
    pvs: tuple
    volumes: tuple


def inventory(command):
    """Read all visible metadata, including foreign/shared/inactive groups.

    --readonly avoids activation and does not report kernel LV usage. Kernel
    dependencies, mounts, swaps and holders are checked independently by host.py.
    Ambiguous/duplicate/missing-device warnings fail closed for LVM candidates.
    """
    result = {}
    for tool, section, columns in (
        ("pvs", "pv", "pv_name,pv_uuid,vg_uuid,pv_attr,pv_missing"),
        ("vgs", "vg", "vg_uuid,vg_seqno,pv_count,vg_attr,vg_sysid,vg_lock_type"),
        ("lvs", "lv", "vg_uuid,lv_uuid,lv_attr"),
    ):
        reply = command(["/usr/bin/" + tool, "--readonly", "--foreign", "--shared",
                         "--all", "--binary", "--reportformat", "json", "--options", columns])
        if reply.returncode or reply.stderr.strip():
            raise Refused("Cannot safely inspect LVM metadata (" + tool + "): "
                          + (reply.stderr.strip()[:1000] or "command failed"))
        try:
            reports = json.loads(reply.stdout)["report"]
            rows = [row for report in reports for row in report.get(section, [])]
            if any(not isinstance(row, dict) for row in rows):
                raise ValueError()
            result[section] = [{key: str(value).strip() for key, value in row.items()} for row in rows]
        except (ValueError, KeyError, TypeError):
            raise Refused("Invalid LVM metadata report.") from None
    return result


def groups_for_disk(node, data):
    """Build an immutable consent fingerprint, or explain why LVM is unsafe."""
    members = {item["path"] for item in walk_devices(node) if item.get("fstype") == "LVM2_member"}
    if not members:
        return ()
    direct = {item["path"] for item in walk_devices(node) if item.get("type") in ("disk", "part")}
    pvs = data["pv"]
    found = [pv for pv in pvs if pv.get("pv_name") in members]
    if len(found) != len(members) or {pv.get("pv_name") for pv in found} != members:
        raise Refused("LVM physical volumes could not be uniquely identified.")
    result = []
    # Unassigned PV labels can be erased without deactivating a group.
    for pv in found:
        if not UUID.fullmatch(pv.get("pv_uuid", "")) or pv.get("pv_missing") != "0":
            raise Refused("LVM has missing or invalid physical volumes.")
        if sum(row.get("pv_uuid") == pv["pv_uuid"] for row in pvs) != 1:
            raise Refused("Duplicate LVM physical-volume identities are protected.")
        if not pv.get("vg_uuid"):
            result.append(Group("", "", ((pv["pv_name"], pv["pv_uuid"]),), ()))
    for uuid in sorted({pv["vg_uuid"] for pv in found if pv.get("vg_uuid")}):
        groups = [vg for vg in data["vg"] if vg.get("vg_uuid") == uuid]
        group_pvs = [pv for pv in pvs if pv.get("vg_uuid") == uuid]
        volumes = [lv for lv in data["lv"] if lv.get("vg_uuid") == uuid]
        if not UUID.fullmatch(uuid) or len(groups) != 1:
            raise Refused("LVM volume groups could not be uniquely identified.")
        vg = groups[0]
        if (not vg.get("pv_count", "").isdigit() or int(vg["pv_count"]) != len(group_pvs)
                or len({pv.get("pv_uuid") for pv in group_pvs}) != len(group_pvs)
                or any(pv.get("pv_name") not in direct or pv.get("pv_missing") != "0"
                       or not UUID.fullmatch(pv.get("pv_uuid", "")) for pv in group_pvs)):
            raise Refused("This LVM group spans another disk or has missing physical volumes.")
        if (len(vg.get("vg_attr", "")) != 7 or vg["vg_attr"][2] != "-" or vg["vg_attr"][3] != "-"
                or vg.get("vg_sysid") or vg.get("vg_lock_type") not in ("", "none")
                or not vg.get("vg_seqno", "").isdigit()):
            raise Refused("Foreign, shared, exported or partial LVM groups are protected.")
        if any(not UUID.fullmatch(lv.get("lv_uuid", "")) for lv in volumes):
            raise Refused("Invalid logical-volume identity.")
        result.append(Group(uuid, vg["vg_seqno"],
                            tuple(sorted((pv["pv_name"], pv["pv_uuid"]) for pv in group_pvs)),
                            tuple(sorted((lv["lv_uuid"], lv.get("lv_attr", "")) for lv in volumes))))
    return tuple(result)


def verified_mappings(node, groups, sysfs=Path("/sys/class/block")):
    """Verify mapper UUIDs, not user-facing VG/LV names or lsblk labels alone."""
    allowed = {"LVM-" + group.uuid.replace("-", "") + uuid.replace("-", "")
               for group in groups for uuid, _ in group.volumes}
    mappings = []
    for item in walk_devices(node):
        if item.get("type") != "lvm":
            continue
        try:
            uuid = (sysfs / item["kname"].rsplit("/", 1)[-1] / "dm/uuid").read_text().strip()
        except (OSError, KeyError):
            raise Refused("Cannot verify an active LVM mapping.") from None
        # Internal thin/cache/RAID mappings append a suffix to the LV UUID.
        if not any(uuid == prefix or uuid.startswith(prefix + "-") for prefix in allowed):
            raise Refused("An active mapper does not belong to the selected disk's LVM group.")
        mappings.append(item["path"])
    return tuple(sorted(set(mappings)))


def deactivate(disk, checked, log):
    """Only change activation after consent and repeated root-side preflight.

    Restrict LVM's device scan as well as selecting the immutable VG UUID.
    Archinstall subsequently removes the old labels while replacing partitions;
    this helper never removes a VG, LV or PV or executes a global vgchange.
    """
    for group in disk.lvm:
        if group.uuid:
            checked(["/usr/bin/vgchange", "--activate", "n", "--select", "vg_uuid=" + group.uuid,
                     "--devices", ",".join(path for path, _ in group.pvs)], log)
    checked(["/usr/bin/udevadm", "settle", "--timeout=30"], log)
