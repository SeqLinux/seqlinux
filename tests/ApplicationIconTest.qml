import QtQuick
// Run as shell.qml beside an isolated copy of seqlinux/components and assets.
import "seqlinux/components"

Item {
    id: root
    Component {
        id: iconFactory
        ApplicationIcon {
            iconName: ""
            implicitSize: 24
        }
    }
    Timer {
        interval: 1
        running: true
        onTriggered: {
            try {
                const fallback = iconFactory.createObject(root, {
                    iconName: "seq-nonexistent-test-icon"
                })
                if (!fallback || !fallback.source.toString().endsWith("/seqlinux/assets/application.svg"))
                    throw new Error("The bundled fallback was not selected")
                const absolute = iconFactory.createObject(root, {
                    iconName: "/tmp/seq icon #test.svg"
                })
                if (!absolute || absolute.source.toString() !== "file:///tmp/seq icon %23test.svg")
                    throw new Error("Absolute desktop icon paths were not escaped correctly: " + absolute.source)
                console.info("PASS: bundled icon fallback and absolute desktop icon path")
                Qt.quit()
            } catch (error) {
                console.error("FAIL:", error)
                Qt.exit(1)
            }
        }
    }
}
