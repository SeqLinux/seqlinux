"""Read-only GPT free-space planning and preservation assertions.

No caller provides geometry or a partition path. Only an inspected, fingerprinted
gap may be selected. Existing partitions are never mounted, resized or formatted.
"""
import hashlib
import json
import re
import uuid
from policy import GIB, MIB, Refused

ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def table(value, path, size, sector):
    data = value.get("partitiontable", {})
    if (data.get("label") != "gpt" or data.get("device") != path
            or data.get("unit") != "sectors" or data.get("sectorsize") != sector):
        raise Refused("Preserving partitions requires a readable GPT disk with matching sector size.")
    try:
        uuid.UUID(data["id"])
        first, last = data["firstlba"], data["lastlba"]
        reserved = (128 * 128 + sector - 1) // sector
        if (type(first) is not int or type(last) is not int or first < 2 + reserved
                or last > size // sector - reserved - 2 or first > last):
            raise ValueError()
        rows, numbers = [], set()
        for original in data.get("partitions", []):
            row = dict(original)
            suffix = row["node"].removeprefix(path + ("p" if path[-1].isdigit() else ""))
            if not re.fullmatch(r"[1-9][0-9]*", suffix):
                raise ValueError()
            number = int(suffix)
            uuid.UUID(row["uuid"])
            uuid.UUID(row["type"])
            start, length = row["start"], row["size"]
            if (number > 128 or number in numbers or type(start) is not int or type(length) is not int
                    or start < first or length <= 0 or start + length - 1 > last):
                raise ValueError()
            numbers.add(number)
            rows.append(row)
        rows.sort(key=lambda row: row["start"])
        if any(a["start"] + a["size"] > b["start"] for a, b in zip(rows, rows[1:])):
            raise ValueError()
        if len(numbers) > 126:
            raise ValueError()
    except (KeyError, ValueError, TypeError, AttributeError):
        raise Refused("Ambiguous, overlapping or unsupported GPT metadata; no free-space installation offered.")
    return {**data, "partitions": rows}


def inspect_table(disk, command):
    reply = command(["/usr/bin/sfdisk", "--json", "--", disk.path])
    if reply.returncode:
        raise Refused("Cannot read the GPT table; use a GPT disk with unallocated space.")
    verify = command(["/usr/bin/sfdisk", "--verify", "--", disk.path])
    if verify.returncode:
        raise Refused("The existing partition table needs repair outside this installer.")
    try:
        return table(json.loads(reply.stdout), disk.path, disk.size, disk.sector)
    except (ValueError, TypeError):
        raise Refused("Invalid GPT inspection response.")


def gaps(storage, disk_size):
    if not storage:
        return []
    data = json.loads(storage)
    sector = data["sectorsize"]
    # Archinstall 4.5 reserves a complete MiB at the physical disk end, even
    # when the GPT's actual backup structures occupy fewer sectors. Intersect
    # both bounds before alignment. A non-integral-MiB disk exposed the old
    # difference; integral-GiB VM disks happened to round to the same boundary.
    installer_end_mib = disk_size // MIB - 1
    cursor = data["firstlba"]
    result = []
    for row in [*data["partitions"], {"start": data["lastlba"] + 1, "size": 0}]:
        start = (cursor * sector + MIB - 1) // MIB
        end = min(row["start"] * sector // MIB, installer_end_mib)
        if (end - start) * MIB >= 32 * GIB:
            key = hashlib.sha256(canonical([data, start, end]).encode()).hexdigest()
            result.append({"id": key, "startMiB": start, "sizeMiB": end - start,
                           "title": f"Unallocated · {(end - start) / 1024:.2f} GiB · offset {start} MiB"})
        cursor = row["start"] + row["size"]
    return result


def plan(disk, space_id):
    if disk.lvm or disk.mappings:
        raise Refused("Free-space mode does not deactivate or modify LVM storage.")
    space = next((item for item in gaps(disk.storage, disk.size) if item["id"] == space_id), None)
    if not space:
        raise Refused("Choose a current unallocated region of at least 32 GiB; refresh if it changed.")
    data = json.loads(disk.storage)
    occupied = {int(re.search(r"[0-9]+$", row["node"])[0]) for row in data["partitions"]}
    numbers = [number for number in range(1, 129) if number not in occupied]
    return [dict(mountpoint="/boot", filesystem="fat32", startMiB=space["startMiB"],
                 sizeMiB=1024, number=numbers[0]),
            dict(mountpoint="/", filesystem="ext4", startMiB=space["startMiB"] + 1024,
                 sizeMiB=space["sizeMiB"] - 1024, number=numbers[1])]


def verify_preserved(disk, layout, command):
    """All original entries must remain exact; only the two planned entries may appear."""
    before, after = json.loads(disk.storage), inspect_table(disk, command)
    for key in ("id", "label", "device", "unit", "sectorsize", "firstlba", "lastlba"):
        if before.get(key) != after.get(key):
            raise Refused("The existing GPT identity or geometry changed unexpectedly.")
    old = {row["node"]: row for row in before["partitions"]}
    new = {row["node"]: row for row in after["partitions"]}
    if any(new.get(path) != row for path, row in old.items()):
        raise Refused("Existing partition metadata changed; installation cannot be reported successful.")
    from policy import partition_path
    expected = {partition_path(disk, row["number"]) for row in layout}
    if set(new) - set(old) != expected:
        raise Refused("Unexpected partitions appeared during free-space installation.")
    for row in layout:
        actual = new[partition_path(disk, row["number"])]
        if (actual["start"] * disk.sector != row["startMiB"] * MIB
                or actual["size"] * disk.sector != row["sizeMiB"] * MIB):
            raise Refused("Created partitions do not match the consented free-space plan.")
