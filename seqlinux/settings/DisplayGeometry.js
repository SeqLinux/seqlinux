// Pure logical-pixel geometry shared by the draft editor and regression tests.
.pragma library

function size(monitor) {
    const mode = monitor.mode === "preferred" ? (monitor.availableModes || [])[0] : monitor.mode
    const match = String(mode || "").match(/^(\d+)x(\d+)/)
    var width = match ? Number(match[1]) : monitor.width
    var height = match ? Number(match[2]) : monitor.height
    if ((monitor.transform || 0) % 2) {
        const previousWidth = width
        width = height
        height = previousWidth
    }
    return {
        width: Math.round(width / monitor.scale),
        height: Math.round(height / monitor.scale)
    }
}

function fromMonitor(monitor) {
    const prefix = monitor.width + "x" + monitor.height + "@"
    const modes = (monitor.availableModes || []).filter(function(mode) {
        return mode.indexOf(prefix) === 0
    })
    modes.sort(function(a, b) {
        return Math.abs(parseFloat(a.split("@")[1]) - monitor.refreshRate)
                - Math.abs(parseFloat(b.split("@")[1]) - monitor.refreshRate)
    })
    // Preserve a current custom/nested mode instead of silently choosing preferred.
    const current = modes[0] || prefix + monitor.refreshRate + "Hz"
    return Object.assign({}, monitor, {
        mode: current,
        availableModes: modes.length ? monitor.availableModes
                                     : (monitor.availableModes || []).concat([current])
    })
}

function position(item, reference, side) {
    const a = size(item), b = size(reference)
    const centeredX = reference.x + Math.round((b.width - a.width) / 2)
    const centeredY = reference.y + Math.round((b.height - a.height) / 2)
    switch (side) {
    case "left":
        return {x: reference.x - a.width, y: centeredY}
    case "right":
        return {x: reference.x + b.width, y: centeredY}
    case "above":
        return {x: centeredX, y: reference.y - a.height}
    default:
        return {x: centeredX, y: reference.y + b.height}
    }
}

function overlaps(item, other) {
    const a = size(item), b = size(other)
    return !item.disabled && !other.disabled
            && item.x < other.x + b.width && item.x + a.width > other.x
            && item.y < other.y + b.height && item.y + a.height > other.y
}

function snap(item, x, y, others) {
    const a = size(item)
    const active = others.filter(function(m) {
        return m.name !== item.name && !m.disabled
    })
    var candidate = Object.assign({}, item, {x: Math.round(x), y: Math.round(y)})
    var choices = []
    active.forEach(function(other) {
        const b = size(other)
        const xs = [other.x, other.x + b.width - a.width, other.x + b.width, other.x - a.width]
        const ys = [other.y, other.y + b.height - a.height, other.y + b.height, other.y - a.height]
        xs.forEach(function(edge) {
            if (Math.abs(candidate.x - edge) < 65)
                candidate.x = edge
        })
        ys.forEach(function(edge) {
            if (Math.abs(candidate.y - edge) < 65)
                candidate.y = edge
        })
        const sides = ["left", "right", "above", "below"]
        sides.forEach(function(side) {
            choices.push(Object.assign({}, item, position(item, other, side)))
        })
    })
    const intersects = active.some(function(other) { return overlaps(candidate, other) })
    if (intersects) {
        choices = choices.filter(function(proposal) {
            return !active.some(function(other) { return overlaps(proposal, other) })
        })
        choices.sort(function(a, b) {
            return Math.pow(a.x - x, 2) + Math.pow(a.y - y, 2)
                    - Math.pow(b.x - x, 2) - Math.pow(b.y - y, 2)
        })
        if (choices.length)
            candidate = choices[0]
    }
    return {x: candidate.x, y: candidate.y}
}

function wholeLogicalPixels(pixels, scale) {
    return [pixels.width, pixels.height].every(function(value) {
        return Math.abs(value / scale - Math.round(value / scale)) < 0.01
    })
}

function validScales(item) {
    const pixels = size(Object.assign({}, item, {scale: 1}))
    const presets = [1, 1.25, 4 / 3, 1.5, 1.6, 1.75, 2, 2.25, 2.5, 3]
    const values = presets.filter(function(scale) {
        return wholeLogicalPixels(pixels, scale)
    }).map(function(scale) {
        // Keep Hyprland's floating-point representation selectable in the UI.
        return Math.abs(scale - item.scale) < 0.0001 ? item.scale : scale
    })
    if (values.indexOf(item.scale) < 0 && wholeLogicalPixels(pixels, item.scale))
        values.push(item.scale)
    return values.sort(function(a, b) { return a - b })
}

function payload(items) {
    return items.map(function(monitor) {
        return {
            output: monitor.name,
            mode: monitor.mode,
            scale: monitor.scale,
            x: Math.round(monitor.x),
            y: Math.round(monitor.y),
            transform: monitor.transform || 0,
            disabled: !!monitor.disabled
        }
    })
}
