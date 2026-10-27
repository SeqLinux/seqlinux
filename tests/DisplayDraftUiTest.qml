// Stage beside seqlinux/ as shell.qml; all backend requests stay in this mock.
import QtQuick
import QtTest
import Quickshell
import "seqlinux/settings"
import "seqlinux/settings/DisplayGeometry.js" as Geometry

ShellRoot {
    QtObject {
        id: backend
        property bool busy: false
        property int calls: 0
        property var data: ({
                                monitors: [
                                    {
                                        name: "A",
                                        description: "Test display A",
                                        width: 1280,
                                        height: 720,
                                        scale: 1,
                                        x: 0,
                                        y: 0,
                                        transform: 0,
                                        refreshRate: 60,
                                        disabled: false,
                                        availableModes: ["1280x720@60.00Hz"]
                                    },
                                    {
                                        name: "B",
                                        description: "Test display B",
                                        width: 1280,
                                        height: 720,
                                        scale: 1,
                                        x: 1280,
                                        y: 0,
                                        transform: 0,
                                        refreshRate: 60,
                                        disabled: false,
                                        availableModes: ["1280x720@60.00Hz"]
                                    }
                                ]
                            })
        function refresh() {
            editor.resetDraft()
        }
        function perform(action, payload) {
            calls++
            return true
        }
    }
    FloatingWindow {
        id: window
        visible: true
        implicitWidth: 720
        implicitHeight: 600
        Item {
            anchors.fill: parent
            clip: true
            DisplaySettings {
                id: editor
                width: 680
                service: backend
            }
            TestCase {
                name: "DisplayDraft"
                property bool relativePassed: false
                property bool dragPassed: false
                windowShown: window.visible
                when: windowShown
                function initTestCase() {
                    editor.resetDraft()
                    wait(100)
                }
                function test_01_relative_position_is_a_draft() {
                    editor.output = "B"
                    editor.arrange("above")
                    compare(editor.selected.y, -720)
                    compare(backend.calls, 0)
                    editor.resetDraft()
                    relativePassed = true
                }
                function test_02_mouse_drag_snaps_without_backend_calls() {
                    const map = findChild(editor, "display-map")
                    const tile = findChild(map, "display-B")
                    verify(tile !== null)
                    mouseDrag(tile, tile.width / 2, tile.height / 2, -80, 80, Qt.LeftButton, Qt.NoModifier,
                              50)
                    verify(editor.dirty)
                    compare(backend.calls, 0)
                    verify(!Geometry.overlaps(editor.draft[0], editor.draft[1]))
                    dragPassed = true
                }
                function cleanupTestCase() {
                    if (relativePassed && dragPassed)
                        console.log("PASS: display draft UI tests completed")
                    else
                        console.error("FAIL: display draft UI tests", relativePassed, dragPassed)
                    Qt.quit()
                }
            }
        }
    }
}
