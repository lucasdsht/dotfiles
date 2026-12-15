pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../../theme"

// App search inside the pill. Type to filter, up/down to move, enter to launch.
Item {
    id: root

    signal done()

    implicitWidth: 440
    implicitHeight: 344

    property string query: ""
    property int selectedIndex: 0
    readonly property int maxResults: 6

    readonly property var results: {
        const q = root.query.trim().toLowerCase()
        let list = DesktopEntries.applications.values.filter(e => !e.noDisplay)
        if (q.length > 0) {
            // rank: name starts with query, then name contains it, then generic name/keywords
            const score = e => {
                const n = e.name.toLowerCase()
                if (n.startsWith(q)) return 0
                if (n.includes(q)) return 1
                if ((e.genericName || "").toLowerCase().includes(q)) return 2
                if ((e.keywords || []).some(k => k.toLowerCase().includes(q))) return 3
                return -1
            }
            list = list.map(e => ({ e: e, s: score(e) }))
                       .filter(x => x.s >= 0)
                       .sort((a, b) => a.s - b.s || a.e.name.localeCompare(b.e.name))
                       .map(x => x.e)
        } else {
            list.sort((a, b) => a.name.localeCompare(b.name))
        }
        return list.slice(0, root.maxResults)
    }

    onResultsChanged: root.selectedIndex = 0

    function reset() {
        input.text = ""
        root.selectedIndex = 0
        input.forceActiveFocus()
    }

    function launch(entry) {
        if (!entry) return
        entry.execute()
        root.done()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // search field
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: height / 2
            color: Colors.surface

            Text {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.search
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 16
            }

            TextInput {
                id: input
                anchors.left: searchIcon.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.text
                selectionColor: Colors.accent
                font.family: Colors.fontFamily
                font.pixelSize: 14
                clip: true
                onTextChanged: root.query = text

                Keys.onDownPressed: root.selectedIndex = Math.min(root.selectedIndex + 1, root.results.length - 1)
                Keys.onUpPressed: root.selectedIndex = Math.max(root.selectedIndex - 1, 0)
                Keys.onTabPressed: root.selectedIndex = (root.selectedIndex + 1) % Math.max(1, root.results.length)
                Keys.onReturnPressed: root.launch(root.results[root.selectedIndex])
                Keys.onEnterPressed: root.launch(root.results[root.selectedIndex])
                Keys.onEscapePressed: root.done()

                Text {
                    visible: input.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search apps"
                    color: Colors.textMuted
                    font: input.font
                }
            }
        }

        // results
        Column {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Repeater {
                model: root.results

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.selectedIndex

                    width: parent.width
                    height: 44
                    radius: 12
                    color: selected ? Qt.alpha(Colors.accent, 0.16) : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Item {
                            id: iconBox
                            readonly property string path: Quickshell.iconPath(row.modelData.icon, true)
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24

                            IconImage {
                                anchors.fill: parent
                                visible: iconBox.path !== ""
                                source: iconBox.path
                                asynchronous: true
                            }

                            // No icon in the theme: show the first letter instead
                            Rectangle {
                                anchors.fill: parent
                                visible: iconBox.path === ""
                                radius: 7
                                color: Qt.alpha(Colors.accent, 0.2)
                                Text {
                                    anchors.centerIn: parent
                                    text: row.modelData.name.charAt(0).toUpperCase()
                                    color: Colors.accent
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: row.selected ? Colors.text : Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 13
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = row.index
                        onClicked: root.launch(row.modelData)
                    }
                }
            }

            Text {
                visible: root.results.length === 0
                text: "No match"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 13
                leftPadding: 12
                topPadding: 8
            }
        }
    }
}
