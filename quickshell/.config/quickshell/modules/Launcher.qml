pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

// App launcher (rofi replacement). Slides up from the bottom edge.
// Lists apps via Quickshell's built-in DesktopEntries -- no .desktop parsing needed.
PopupPanel {
    id: root

    edge: "bottom"
    panelWidth: 600
    panelHeight: 420
    margin: 0
    slideDistance: 600
    keyboardExclusive: true
    panelNamespace: "quickshell:launcher"

    property string query: ""
    property var filteredApps: []
    property int selectedIndex: 0

    function show() {
        root.query = ""
        updateFiltered()
        root.visible = true
        root._open = true
    }

    function updateFiltered() {
        const q = root.query.toLowerCase()
        let list = DesktopEntries.applications.values.filter(e => !e.noDisplay)

        if (q.length > 0) {
            list = list.filter(e =>
                e.name.toLowerCase().includes(q) ||
                (e.genericName && e.genericName.toLowerCase().includes(q))
            )
        }

        list.sort((a, b) => a.name.localeCompare(b.name))
        root.filteredApps = list.slice(0, 9)
        root.selectedIndex = 0
    }

    function launch(entry) {
        if (!entry) return
        entry.execute()
        root.hide()
    }

    onVisibleChanged: {
        if (root.visible) searchInput.forceActiveFocus()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: Colors.radiusSmall
            color: Colors.background
            border.color: Colors.border
            border.width: Colors.borderWidth

            TextInput {
                id: searchInput
                anchors.fill: parent
                anchors.margins: 12
                verticalAlignment: TextInput.AlignVCenter
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 15
                clip: true

                onTextChanged: {
                    root.query = text
                    root.updateFiltered()
                }

                Keys.onDownPressed: {
                    if (root.selectedIndex < root.filteredApps.length - 1) root.selectedIndex++
                }
                Keys.onUpPressed: {
                    if (root.selectedIndex > 0) root.selectedIndex--
                }
                Keys.onReturnPressed: root.launch(root.filteredApps[root.selectedIndex])
                Keys.onEnterPressed: root.launch(root.filteredApps[root.selectedIndex])
                Keys.onEscapePressed: root.hide()

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search apps..."
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 15
                    visible: searchInput.text.length === 0
                }
            }
        }

        ListView {
            id: resultsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: root.filteredApps
            currentIndex: root.selectedIndex
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 100

            delegate: Rectangle {
                id: resultRow
                required property var modelData
                required property int index

                width: resultsList.width
                height: 48
                radius: Colors.radiusSmall
                color: index === root.selectedIndex ? Colors.surfaceAlt : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        source: Quickshell.iconPath(resultRow.modelData.icon, "")
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: resultRow.modelData.name
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: resultRow.modelData.genericName
                            visible: text.length > 0
                            color: Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.selectedIndex = resultRow.index
                    onClicked: root.launch(resultRow.modelData)
                }
            }
        }
    }
}
