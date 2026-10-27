import QtQuick
import "../seqlinux/settings/DisplayGeometry.js" as Geometry

Item {
    id: root
    function check(value, message) {
        if (!value)
            throw new Error(message)
    }
    Component.onCompleted: {
        Qt.callLater(function () {
            try {
                root.run()
                console.info("PASS: display geometry")
                Qt.quit()
            } catch (error) {
                console.error("FAIL:", error)
                Qt.exit(1)
            }
        })
    }
    function run() {
        const left = {
            name: "A",
            width: 1920,
            height: 1080,
            scale: 1,
            x: 0,
            y: 0,
            transform: 0,
            mode: "1920x1080@60.00Hz"
        }
        const right = Object.assign({}, left, {
                                        name: "B",
                                        x: 1920
                                    })
        check(Geometry.position(right, left, "right").x === 1920, "Right placement")
        check(Geometry.position(right, left, "above").y === -1080, "Above placement")
        check(!Geometry.overlaps(left, right), "Touching displays do not overlap")
        check(Geometry.overlaps(left, Object.assign({}, right, {
                                                        x: 100
                                                    })), "Overlap detected")
        check(Geometry.snap(right, 1900, 12, [left, right]).x === 1920, "Near edges snap together")
        const snapped = Geometry.snap(right, 500, 0, [left, right])
        check(!Geometry.overlaps(left, Object.assign({}, right, snapped)),
              "Dropping on a screen moves outside it")
        check(Geometry.size(Object.assign({}, left, {
                                              scale: 1.5,
                                              transform: 1
                                          })).width === 720, "Scale and rotation")
        check(Geometry.validScales(left).indexOf(1.4) < 0, "Invalid fractional scale omitted")
        check(Geometry.payload([left])[0].output === "A", "Payload uses native output name")
    }
}
