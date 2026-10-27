pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../components"
import "CalendarModel.js" as CalendarModel

PanelWindow {
    id: root
    property var targetScreen: null
    property bool previewMode: true
    property bool presented: false
    property date month: new Date()
    property date selectedDate: new Date()
    readonly property var days: CalendarModel.cells(month, Preferences.calendarWeekStart)
    readonly property var weeks: CalendarModel.weekNumbers(month, Preferences.calendarWeekStart)
    readonly property string selectedKey: CalendarModel.dateKey(selectedDate)
    readonly property string todayKey: CalendarModel.dateKey(clock.date)

    // This window is a date browser, not an event store or system clock editor.
    screen: targetScreen || Quickshell.screens[0]
    visible: presented
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "seqshell-calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: presented ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function show(requestedScreen) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        today()
        presented = true
        Qt.callLater(function () {
            keyboard.forceActiveFocus()
        })
    }

    function close() {
        presented = false
    }

    function toggle(requestedScreen) {
        if (presented)
            close()
        else
            show(requestedScreen)
    }

    function today() {
        month = CalendarModel.shiftMonth(clock.date, 0)
        selectedDate = clock.date
    }

    function moveMonth(offset) {
        month = CalendarModel.shiftMonth(month, offset)
    }

    function selectDate(date) {
        selectedDate = date
        if (date.getMonth() !== month.getMonth() || date.getFullYear() !== month.getFullYear()) {
            month = CalendarModel.shiftMonth(date, 0)
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Item {
        id: keyboard
        Keys.onPressed: function (event) {
            switch (event.key) {
            case Qt.Key_Escape:
                root.close()
                break
            case Qt.Key_Left:
                root.selectDate(CalendarModel.shiftDay(root.selectedDate, -1))
                break
            case Qt.Key_Right:
                root.selectDate(CalendarModel.shiftDay(root.selectedDate, 1))
                break
            case Qt.Key_Up:
                root.selectDate(CalendarModel.shiftDay(root.selectedDate, -7))
                break
            case Qt.Key_Down:
                root.selectDate(CalendarModel.shiftDay(root.selectedDate, 7))
                break
            case Qt.Key_PageUp:
                root.moveMonth(-1)
                break
            case Qt.Key_PageDown:
                root.moveMonth(1)
                break
            case Qt.Key_Home:
                root.today()
                break
            default:
                return
            }
            event.accepted = true
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Rectangle {
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: (root.previewMode ? 52 : Preferences.barMargin) + Theme.barHeight + 10
        }
        width: Math.min(390, root.width - 24)
        height: content.implicitHeight + 32
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 16
            }
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.month.toLocaleDateString(Qt.locale("en_US"), "MMMM yyyy")
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                ActionButton {
                    text: "‹"
                    tooltip: "Previous month (Page Up)"
                    onClicked: root.moveMonth(-1)
                }
                ActionButton {
                    text: "›"
                    tooltip: "Next month (Page Down)"
                    onClicked: root.moveMonth(1)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    visible: Preferences.calendarWeekNumbers
                    Layout.preferredWidth: 24
                    text: "Wk"
                    color: Theme.textMuted
                    font.pixelSize: 10
                }
                Repeater {
                    model: CalendarModel.weekdayNames(Preferences.calendarWeekStart)
                    Text {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: modelData
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Column {
                    visible: Preferences.calendarWeekNumbers
                    Layout.preferredWidth: 24
                    spacing: 4
                    Repeater {
                        model: root.weeks
                        Text {
                            required property int modelData
                            width: 24
                            height: 34
                            text: modelData
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            color: Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 10
                        }
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    columnSpacing: 4
                    rowSpacing: 4
                    Repeater {
                        model: root.days
                        CalendarDay {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            day: modelData
                            selected: modelData.key === root.selectedKey
                            today: modelData.key === root.todayKey
                            onClicked: root.selectDate(modelData.date)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.border
            }
            Text {
                Layout.fillWidth: true
                text: root.selectedDate.toLocaleDateString(Qt.locale("en_US"), "dddd, d MMMM yyyy")
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            RowLayout {
                ActionButton {
                    text: "Today"
                    tooltip: "Jump to today (Home)"
                    onClicked: root.today()
                }
                Item {
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: "Close"
                    onClicked: root.close()
                }
            }
        }
    }
}
