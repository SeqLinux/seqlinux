"""Build a new GPT layout from sizes, never from caller-provided device paths."""
from policy import GIB, MIB, Refused

MOUNTS = {"/boot", "/", "/home", "/var", "/srv", "/opt"}


def validate_request(mode, rows):
    if mode not in ("erase", "manual", "preserve") or not isinstance(rows, list):
        raise Refused("Choose automatic or custom partitioning.")
    if mode in ("erase", "preserve"):
        if rows:
            raise Refused("Automatic partitioning does not accept a custom layout.")
        return []
    if not 2 <= len(rows) <= len(MOUNTS):
        raise Refused("A custom layout requires EFI and root partitions.")
    seen = set()
    result = []
    for index, row in enumerate(rows):
        if not isinstance(row, dict) or set(row) != {"mountpoint", "filesystem", "sizeMiB"}:
            raise Refused("Invalid partition fields.")
        mount, filesystem, size = row["mountpoint"], row["filesystem"], row["sizeMiB"]
        if not isinstance(mount, str) or mount not in MOUNTS or mount in seen:
            raise Refused("Choose a unique supported mount point for each partition.")
        if filesystem != ("fat32" if mount == "/boot" else "ext4"):
            raise Refused("EFI requires FAT32; Linux partitions currently require ext4.")
        if type(size) is not int or size < 0 or size > 2 ** 40:
            raise Refused("Partition sizes must be whole MiB, not negative or fractional.")
        minimum = 512 if mount == "/boot" else 20480 if mount == "/" else 1024
        if (size == 0 and (index != len(rows) - 1 or mount == "/boot")) or (0 < size < minimum):
            raise Refused("A partition is too small, or the remaining-space partition is not last.")
        if mount == "/boot" and size > 4096:
            raise Refused("Choose an EFI partition between 512 and 4096 MiB.")
        seen.add(mount)
        result.append(dict(row))
    if [row["mountpoint"] for row in result[:2]] != ["/boot", "/"]:
        raise Refused("EFI and root must be the first two partitions.")
    return result


def plan(mode, rows, disk, space_id=""):
    """Use MiB alignment and reserve both GPT headers, including the disk end."""
    if disk.sector not in (512, 4096) or disk.size < 32 * GIB:
        raise Refused("Unsupported disk geometry.")
    rows = validate_request(mode, rows)
    if mode == "preserve":
        from free_space import plan as free_space_plan
        return free_space_plan(disk, space_id)
    if mode == "erase":
        rows = [{"mountpoint": "/boot", "filesystem": "fat32", "sizeMiB": 1024},
                {"mountpoint": "/", "filesystem": "ext4", "sizeMiB": 0}]
    end = disk.size // MIB - 1
    cursor = 1
    result = []
    for number, row in enumerate(rows, 1):
        size = row["sizeMiB"] or end - cursor
        minimum = 512 if row["mountpoint"] == "/boot" else 20480 if row["mountpoint"] == "/" else 1024
        if size < minimum or cursor + size > end:
            raise Refused("The partition layout exceeds the disk or leaves a partition too small.")
        result.append({**row, "sizeMiB": size, "startMiB": cursor, "number": number})
        cursor += size
    return result
