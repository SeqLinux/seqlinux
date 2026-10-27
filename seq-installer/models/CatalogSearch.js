// Shared, side-effect-free search for timezone and keyboard catalogues.
.pragma library

function normalized(value) {
    const text = String(value || "").toLowerCase().replace(/_/g, " ")
    return typeof text.normalize === "function" ? text.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : text
}

function matches(values, query) {
    const haystack = normalized(values.join(" "))
    return normalized(query).trim().split(/\s+/).every(function(term) {
        return haystack.indexOf(term) >= 0
    })
}
