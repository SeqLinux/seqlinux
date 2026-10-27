// Read-only visual planner. The privileged Python planner validates independently.
// The revision argument makes edits through ListModel.setProperty reactive.
function snapshot(model, revision) {
    const rows = []
    for (let i = 0; i < model.count; ++i) {
        const row = model.get(i)
        rows.push({mountpoint: row.mountpoint, filesystem: row.filesystem, sizeMiB: row.sizeMiB})
    }
    return rows
}
function build(mode, draft, diskGiB, space) {
    if (mode === "preserve") {
        if (!space || space.sizeMiB < 32768)
            return {valid: false, error: "Choose unallocated space of at least 32 GiB. Shrink a Windows volume in Windows first; do not format the freed space.", rows: [], freeMiB: 0}
        return {valid: true, error: "", freeMiB: 0, rows: [
            {mountpoint: "/boot", filesystem: "fat32", startMiB: space.startMiB, sizeMiB: 1024},
            {mountpoint: "/", filesystem: "ext4", startMiB: space.startMiB + 1024, sizeMiB: space.sizeMiB - 1024}
        ]}
    }
    const end = Math.floor(diskGiB * 1024) - 1
    const request = mode === "erase" ? [
        {mountpoint: "/boot", filesystem: "fat32", sizeMiB: 1024},
        {mountpoint: "/", filesystem: "ext4", sizeMiB: 0}
    ] : draft
    let cursor = 1
    const rows = []
    const seen = []
    let error = ""
    if (!(diskGiB >= 32))
        error = "Choose a disk of at least 32 GiB."
    for (let i = 0; i < request.length; ++i) {
        const row = request[i]
        const size = row.sizeMiB === 0 ? end - cursor : row.sizeMiB
        const minimum = row.mountpoint === "/boot" ? 512 : row.mountpoint === "/" ? 20480 : 1024
        if (["/boot", "/", "/home", "/var", "/srv", "/opt"].indexOf(row.mountpoint) < 0
            || seen.indexOf(row.mountpoint) >= 0)
            error = "Each partition needs a unique supported mount point."
        else if (row.filesystem !== (row.mountpoint === "/boot" ? "fat32" : "ext4"))
            error = "Use FAT32 for EFI and ext4 for Linux partitions."
        else if (!Number.isInteger(size) || row.sizeMiB < 0 || size < minimum || cursor + size > end)
            error = "The layout exceeds the disk, or a partition is too small."
        else if (row.sizeMiB === 0 && i !== request.length - 1)
            error = "Only the last partition can use all remaining space."
        else if (row.mountpoint === "/boot" && (row.sizeMiB === 0 || size > 4096))
            error = "Choose an EFI size between 512 and 4096 MiB."
        seen.push(row.mountpoint)
        rows.push({mountpoint: row.mountpoint, filesystem: row.filesystem, sizeMiB: size,
                   startMiB: cursor, number: i + 1})
        cursor += size
    }
    if (request.length < 2 || request.length > 6 || request[0].mountpoint !== "/boot" || request[1].mountpoint !== "/")
        error = "EFI and root must be the first two partitions."
    return {valid: error === "", error: error, rows: rows, freeMiB: Math.max(0, end - cursor)}
}
