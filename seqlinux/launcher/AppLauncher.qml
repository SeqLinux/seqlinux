// Search native desktop entries and execute their desktop-defined launch actions.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../config"
import "../components"

PanelWindow {
    id: launcher

    property bool presented: false
    property bool windowVisible: false
    property var targetScreen: null
    property var filteredApplications: []

    screen: targetScreen || Quickshell.screens[0]
    visible: windowVisible
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true
    color: "transparent"
    WlrLayershell.namespace: "seqshell-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: windowVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function show(requestedScreen) {
        targetScreen = requestedScreen || Quickshell.screens[0]
        windowVisible = true
        presented = true
        search.text = ""
        refreshApplications()
        Qt.callLater(function () {
            search.forceActiveFocus()
        })
    }

    function close() {
        if (!windowVisible)
            return
        presented = false
        closeTimer.restart()
    }

    function toggle(requestedScreen) {
        if (windowVisible && presented)
            close()
        else
            show(requestedScreen)
    }

    function setQuery(query) {
        search.text = query
        search.forceActiveFocus()
    }

    function searchableText(entry) {
        return [entry.name, entry.genericName, entry.comment, entry.keywords ? entry.keywords.join(" ") : ""].join(
                    " ").toLowerCase()
    }

    function score(entry, query) {
        if (query.length === 0)
            return 0
        var name = entry.name.toLowerCase()
        if (name === query)
            return 1000
        if (name.indexOf(query) === 0)
            return 700
        var genericName = (entry.genericName || "").toLowerCase()
        if (genericName.indexOf(query) === 0)
            return 500
        return searchableText(entry).indexOf(query) >= 0 ? 200 : -1
    }

    function refreshApplications() {
        var query = search.text.trim().toLowerCase()
        var source = DesktopEntries.applications.values || []
        var matches = []

        for (var i = 0; i < source.length; ++i) {
            var entry = source[i]
            if (!entry || entry.noDisplay || !entry.name)
                continue
            var rank = score(entry, query)
            if (rank >= 0)
                matches.push({
                                 entry: entry,
                                 rank: rank,
                                 name: entry.name.toLowerCase()
                             })
        }

        matches.sort(function (a, b) {
            return b.rank !== a.rank ? b.rank - a.rank : a.name.localeCompare(b.name)
        })
        filteredApplications = matches.slice(0, 80).map(function (item) {
            return item.entry
        })
        results.currentIndex = filteredApplications.length > 0 ? 0 : -1
    }

    function launch(entry) {
        if (!entry)
            return
        close()
        entry.execute()
    }

    Timer {
        id: closeTimer
        interval: Theme.animationNormal
        onTriggered: launcher.windowVisible = false
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            launcher.refreshApplications()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.overlay
        opacity: launcher.presented ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: launcher.close()
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.max(300, Math.min(Preferences.launcherWidth, launcher.width - 32))
        height: Math.max(180, Math.min(launcher.height - 48, Math.max(180, 120 + Math.min(
                                                                          Preferences.launcherRows,
                                                                          launcher.filteredApplications.length)
                                                                      * 60)))
        radius: Theme.radiusLarge
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: launcher.presented ? 1 : 0
        scale: launcher.presented ? 1 : 0.96

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animationNormal
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animationSlow
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Theme.animationNormal
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: function (mouse) {
                mouse.accepted = true
            }
        }

        Rectangle {
            id: searchBox
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 16
            }
            height: 52
            radius: 14
            color: Theme.surface
            border.width: search.activeFocus ? 1 : 0
            border.color: Theme.accent

            Text {
                anchors {
                    left: parent.left
                    leftMargin: 16
                    verticalCenter: parent.verticalCenter
                }
                text: "󰍉"
                color: Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 16
            }

            TextInput {
                id: search
                anchors {
                    left: parent.left
                    leftMargin: 48
                    right: parent.right
                    rightMargin: 55
                    verticalCenter: parent.verticalCenter
                }
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: "#0d160f"
                font.family: Theme.uiFont
                font.pixelSize: 16
                clip: true
                onTextChanged: launcher.refreshApplications()

                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Escape) {
                        launcher.close()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Down) {
                        if (results.count > 0) {
                            results.currentIndex = Math.min(results.count - 1, results.currentIndex + 1)
                            results.positionViewAtIndex(results.currentIndex, ListView.Contain)
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_Up) {
                        if (results.count > 0) {
                            results.currentIndex = Math.max(0, results.currentIndex - 1)
                            results.positionViewAtIndex(results.currentIndex, ListView.Contain)
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (results.currentIndex >= 0)
                            launcher.launch(launcher.filteredApplications[results.currentIndex])
                        event.accepted = true
                    }
                }
            }

            Text {
                visible: search.text.length === 0
                anchors {
                    left: search.left
                    verticalCenter: parent.verticalCenter
                }
                text: "Search applications"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 16
            }

            Text {
                anchors {
                    right: parent.right
                    rightMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                text: "ESC"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        ListView {
            id: results
            anchors {
                top: searchBox.bottom
                topMargin: 10
                left: parent.left
                right: parent.right
                bottom: footer.top
                leftMargin: 10
                rightMargin: 10
            }
            model: launcher.filteredApplications
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1

            delegate: Rectangle {
                id: result
                required property var modelData
                required property int index
                property var entry: modelData

                width: results.width
                height: 58
                radius: 13
                color: results.currentIndex === index ? Theme.accentSoft : resultMouse.containsMouse
                                                        ? Theme.surfaceHover : "transparent"
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animationFast
                    }
                }

                ApplicationIcon {
                    id: appIcon
                    visible: Preferences.launcherIcons
                    anchors {
                        left: parent.left
                        leftMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    implicitSize: 34
                    iconName: result.entry.icon || ""
                }

                Column {
                    anchors {
                        left: Preferences.launcherIcons ? appIcon.right : parent.left
                        leftMargin: 12
                        right: parent.right
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 2
                    Text {
                        width: parent.width
                        text: result.entry.name
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: Preferences.launcherDescriptions
                        width: parent.width
                        text: result.entry.genericName || result.entry.comment || "Application"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: resultMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: results.currentIndex = result.index
                    onClicked: launcher.launch(result.entry)
                }
            }

            Text {
                visible: results.count === 0
                anchors.centerIn: parent
                text: "No applications found"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 13
            }
        }

        Item {
            id: footer
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 42
            Text {
                anchors {
                    left: parent.left
                    leftMargin: 18
                    verticalCenter: parent.verticalCenter
                }
                text: results.count + (results.count === 1 ? " result" : " results")
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
            }
            Text {
                anchors {
                    right: parent.right
                    rightMargin: 18
                    verticalCenter: parent.verticalCenter
                }
                text: "↑ ↓ navigate   ↵ open"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
            }
        }
    }
}
