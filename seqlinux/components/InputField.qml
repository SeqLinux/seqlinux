// Shared input styling used by settings and authentication forms.
import QtQuick
import QtQuick.Controls
import "../config"

TextField {
    color: Theme.text
    placeholderTextColor: Theme.textMuted
    font.family: Theme.uiFont
    font.pixelSize: 12
    selectByMouse: true
    padding: 12
    background: Rectangle {
        implicitHeight: 42
        radius: Theme.radiusMedium
        color: Theme.surface
        border.width: 1
        border.color: parent.activeFocus ? Theme.accent : Theme.border
    }
}
