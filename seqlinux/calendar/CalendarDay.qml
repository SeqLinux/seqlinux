import QtQuick
import "../config"
import "../components"

HoverButton {
    id: root
    required property var day
    property bool selected: false
    property bool today: false
    implicitHeight: 34
    active: selected
    border.width: today ? 1 : 0
    border.color: Theme.accent
    opacity: day.inMonth ? 1 : 0.45
    tooltip: day.date.toLocaleDateString(Qt.locale("en_US"), "dddd, d MMMM yyyy")

    Text {
        anchors.centerIn: parent
        text: root.day.day
        color: root.selected || root.today ? Theme.accent : root.day.weekend ? Theme.textMuted : Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 12
        font.weight: root.today ? Font.DemiBold : Font.Normal
    }
}
