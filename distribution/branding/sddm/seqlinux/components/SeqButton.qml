import QtQuick
import QtQuick.Controls

Button {
    id: control
    property bool primary: false
    property bool quiet: false
    implicitHeight: 44
    leftPadding: 16
    rightPadding: 16
    font.family: "Noto Sans"
    font.pixelSize: 13
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45
    contentItem: Text {
        text: control.text
        font: control.font
        color: control.primary ? "#0a2115" : "#d6e2db"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: 11
        color: control.primary ? (control.down ? "#5bb37c" : control.hovered ? "#98eab4" : "#7dd69c") :
                                 control.down ? "#314139" : control.hovered ? "#29372f" : control.quiet ? "transparent" : "#202c25"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? "#a4efbd" : control.primary || control.quiet ? "transparent" : "#34453b"
        Behavior on color { ColorAnimation { duration: 100 } }
    }
}
