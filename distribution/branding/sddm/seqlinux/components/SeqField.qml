import QtQuick
import QtQuick.Controls

TextField {
    id: control
    implicitHeight: 46
    leftPadding: 13
    rightPadding: 13
    color: "#edf5ef"
    placeholderTextColor: "#77867d"
    selectionColor: "#7dd69c"
    selectedTextColor: "#0a2115"
    font.family: "Noto Sans"
    font.pixelSize: 14
    selectByMouse: true
    background: Rectangle {
        radius: 10
        color: "#121b16"
        border.color: control.activeFocus ? "#7dd69c" : "#344139"
        border.width: control.activeFocus ? 2 : 1
    }
}
