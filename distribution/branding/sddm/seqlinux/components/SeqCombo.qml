pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

ComboBox {
    id: control
    implicitHeight: 46
    leftPadding: 13
    rightPadding: 32
    font.family: "Noto Sans"
    font.pixelSize: 14
    contentItem: Text {
        text: control.displayText
        color: "#edf5ef"
        font: control.font
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Text {
        text: "⌄"
        color: "#a5b7aa"
        font.pixelSize: 18
        x: control.width - 25
        anchors.verticalCenter: parent.verticalCenter
    }
    background: Rectangle {
        radius: 10
        color: "#121b16"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? "#7dd69c" : "#344139"
    }
    delegate: ItemDelegate {
        id: entry
        required property int index
        width: control.width - 8
        height: 40
        highlighted: control.highlightedIndex === index
        contentItem: Text {
            text: control.textAt(entry.index)
            color: "#edf5ef"
            font: control.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 7
            color: entry.highlighted ? "#304b39" : "transparent"
        }
    }
    popup: Popup {
        y: control.height + 5
        width: control.width
        padding: 4
        implicitHeight: Math.min(contentItem.implicitHeight + 8, 220)
        background: Rectangle { radius: 11; color: "#17231c"; border.color: "#405347" }
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
    }
}
