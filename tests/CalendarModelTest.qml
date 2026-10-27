import QtQuick
import "../seqlinux/calendar/CalendarModel.js" as CalendarModel

Item {
    id: root
    // Exercise the pure production helpers without a compositor or live shell.
    function check(condition, message) {
        if (!condition)
            throw new Error(message)
    }

    // Run after the runtime has connected its engine quit signal.
    Timer {
        interval: 1
        running: true
        onTriggered: root.run()
    }

    function run() {
        try {
            let monthsChecked = 0
            for (let year = 2000; year < 2400; ++year) {
                for (let month = 0; month < 12; ++month) {
                    for (let start of [0, 1]) {
                        const date = new Date(year, month, 1, 12)
                        const cells = CalendarModel.cells(date, start)
                        const expected = new Date(year, month + 1, 0, 12).getDate()
                        check(cells.length === 42, "Grid must contain six complete weeks")
                        check(cells[0].date.getDay() === start, "Wrong first weekday")
                        check(cells.filter(function (cell) {
                            return cell.inMonth
                        }).length === expected, "Wrong number of days: " + year + "-" + (month + 1))
                        check(new Set(cells.map(function (cell) {
                            return cell.key
                        })).size === 42, "Calendar contains duplicate dates")
                        check(CalendarModel.weekNumbers(date, start).every(function (week) {
                            return week >= 1 && week <= 53
                        }), "ISO week outside valid range")
                        monthsChecked++
                    }
                }
            }
            check(CalendarModel.isoWeek(new Date(2021, 0, 1, 12)) === 53, "ISO previous-year boundary")
            check(CalendarModel.isoWeek(new Date(2024, 11, 30, 12)) === 1, "ISO next-year boundary")
            check(CalendarModel.shiftMonth(new Date(2026, 0, 31, 12), 1).getDate() === 1,
                  "Month navigation overflow")

            console.info("PASS: " + monthsChecked + " month/week-start cases and ISO year boundaries")
            Qt.quit()
        } catch (error) {
            console.error("FAIL:", error)
            Qt.exit(1)
        }
    }
}
