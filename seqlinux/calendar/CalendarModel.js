.pragma library

// Pure date helpers. Construct local dates at noon to avoid DST midnight edges.
function dateKey(date) {
    return date.getFullYear() + "-" + (date.getMonth() + 1) + "-" + date.getDate();
}

function shiftMonth(date, offset) {
    return new Date(date.getFullYear(), date.getMonth() + offset, 1, 12);
}

function shiftDay(date, offset) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + offset, 12);
}

function cells(month, weekStart) {
    var first = new Date(month.getFullYear(), month.getMonth(), 1, 12);
    var offset = (first.getDay() - weekStart + 7) % 7;
    var result = [];
    for (var index = 0; index < 42; ++index) {
        var date = shiftDay(first, index - offset);
        result.push({ date: date, key: dateKey(date), day: date.getDate(),
            inMonth: date.getMonth() === month.getMonth(), weekend: date.getDay() === 0 || date.getDay() === 6 });
    }
    return result;
}

function weekdayNames(weekStart) {
    var names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    return names.slice(weekStart).concat(names.slice(0, weekStart));
}

function isoWeek(date) {
    // ISO weeks belong to the year containing their Thursday, not January 1.
    var thursday = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
    thursday.setUTCDate(thursday.getUTCDate() + 4 - (thursday.getUTCDay() || 7));
    var yearStart = new Date(Date.UTC(thursday.getUTCFullYear(), 0, 1));
    return Math.ceil(((thursday - yearStart) / 86400000 + 1) / 7);
}

function weekNumbers(month, weekStart) {
    var days = cells(month, weekStart);
    var numbers = [];
    for (var row = 0; row < 6; ++row) {
        // Use each row's Thursday even when the visual week starts on Sunday.
        numbers.push(isoWeek(days[row * 7 + (weekStart === 1 ? 3 : 4)].date));
    }
    return numbers;
}
