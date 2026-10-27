import QtQuick
import Quickshell
import Quickshell.Wayland

// A visible two-pixel surface must actually attach a buffer. An invisible window
// or an OpenGL version string cannot detect the vmwgfx DMA-BUF failure.
ShellRoot {
    PanelWindow {
        anchors { top: true; left: true }
        implicitWidth: 2
        implicitHeight: 2
        color: "#101010"
        exclusionMode: ExclusionMode.Ignore
        focusable: false
        WlrLayershell.namespace: "seq-render-probe"
        Timer {
            interval: 1200
            running: true
            onTriggered: Qt.quit()
        }
    }
}
