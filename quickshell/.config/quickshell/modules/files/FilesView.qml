pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../theme"

// The files themselves, as a grid (image thumbnails) or a list (size, date).
// Click selects, Ctrl+click toggles, Shift+click selects a range,
// double-click opens, right-click opens the menu.
Item {
    id: root

    required property var fm
    signal contextMenu(var item, real x, real y)

    readonly property int columns: Math.max(1, Math.floor(grid.width / 132))

    function ensureVisible(i) {
        if (root.fm.viewMode === "grid") grid.positionViewAtIndex(i, GridView.Contain)
        else list.positionViewAtIndex(i, ListView.Contain)
    }

    function clicked(index, mouse) {
        if (mouse.modifiers & Qt.ControlModifier) root.fm.toggleSelect(index)
        else if (mouse.modifiers & Qt.ShiftModifier) root.fm.rangeSelect(index)
        else root.fm.selectOnly(index)
    }

    function rightClicked(index, item, x, y) {
        if (!root.fm.selected[item.path]) root.fm.selectOnly(index)
        root.contextMenu(item, x, y)
    }

    function formatSize(b) {
        if (b < 1024) return b + " B"
        const u = ["KB", "MB", "GB", "TB"]
        let i = -1
        do { b /= 1024; i++ } while (b >= 1024 && i < u.length - 1)
        return (b < 10 ? b.toFixed(1) : Math.round(b)) + " " + u[i]
    }

    function formatDate(t) {
        if (!t) return ""
        const d = new Date(t * 1000)
        const now = new Date()
        return d.toDateString() === now.toDateString() ? Qt.formatDateTime(d, "hh:mm")
             : d.getFullYear() === now.getFullYear() ? Qt.formatDateTime(d, "d MMM")
             : Qt.formatDateTime(d, "d MMM yyyy")
    }

    readonly property bool cutMode: root.fm.clip.mode === "cut"

    // background: click clears, right-click opens the folder menu
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) { root.fm.selected = ({}); root.contextMenu(null, mouse.x, mouse.y) }
            else { root.fm.selected = ({}); root.fm.cursor = -1 }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.fm.shown.length === 0
        text: root.fm.query ? "No match" : "Empty folder"
        color: Colors.textMuted
        font.family: Colors.fontFamily
        font.pixelSize: 13
    }

    // ---------------- grid ----------------
    GridView {
        id: grid
        visible: root.fm.viewMode === "grid"
        anchors.fill: parent
        anchors.margins: 10
        clip: true
        cellWidth: Math.floor(width / root.columns)
        cellHeight: 132
        boundsBehavior: Flickable.StopAtBounds
        model: root.fm.shown
        interactive: true

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool selected: !!root.fm.selected[modelData.path]
            readonly property bool focused: index === root.fm.cursor
            readonly property string kind: FileIcons.kind(modelData)

            width: grid.cellWidth
            height: grid.cellHeight
            opacity: root.cutMode && root.fm.clip.paths.includes(modelData.path) ? 0.45 : 1

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 16
                color: cell.selected ? Qt.alpha(Colors.accent, 0.2) : cellArea.containsMouse ? Colors.surface : "transparent"
                border.width: cell.focused ? 2 : 0
                border.color: Qt.alpha(Colors.accent, 0.8)
                Behavior on color { ColorAnimation { duration: 100 } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68

                        Text {
                            visible: cell.kind !== "image" || thumb.status !== Image.Ready
                            anchors.centerIn: parent
                            text: FileIcons.iconFor(cell.modelData)
                            color: cell.modelData.isDir ? Colors.accent : Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 44
                        }

                        Image {
                            id: thumb
                            visible: cell.kind === "image"
                            anchors.centerIn: parent
                            width: Math.min(parent.width, 96)
                            height: parent.height
                            source: cell.kind === "image" ? "file://" + cell.modelData.path : ""
                            sourceSize.width: 192
                            sourceSize.height: 136
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: true
                        }

                        // git repo / symlink badges
                        Text {
                            visible: cell.modelData.git || cell.modelData.isLink
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.bottom: parent.bottom
                            text: FileIcons.glyph(cell.modelData.git ? "branch" : "link")
                            color: Colors.accent
                            font.family: Colors.fontFamily
                            font.pixelSize: 14
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: cell.modelData.rel || cell.modelData.name
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideMiddle
                        color: cell.selected ? Colors.text : cell.modelData.hidden ? Colors.textMuted : Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: cellArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const p = mapToItem(root, mouse.x, mouse.y)
                            root.rightClicked(cell.index, cell.modelData, p.x, p.y)
                        } else root.clicked(cell.index, mouse)
                    }
                    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) root.fm.activate(cell.modelData) }
                }
            }
        }
    }

    // ---------------- list ----------------
    ColumnLayout {
        visible: root.fm.viewMode === "list"
        anchors.fill: parent
        anchors.margins: 10
        spacing: 4

        // header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            spacing: 12
            Item { Layout.preferredWidth: 20 }
            HeaderText { Layout.fillWidth: true; text: "Name" }
            HeaderText { Layout.preferredWidth: 110; text: "Modified" }
            HeaderText { Layout.preferredWidth: 80; text: "Size"; horizontalAlignment: Text.AlignRight }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 1
            boundsBehavior: Flickable.StopAtBounds
            model: root.fm.shown

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: !!root.fm.selected[modelData.path]
                readonly property bool focused: index === root.fm.cursor

                width: list.width
                height: 36
                radius: 12
                opacity: root.cutMode && root.fm.clip.paths.includes(modelData.path) ? 0.45 : 1
                color: selected ? Qt.alpha(Colors.accent, 0.2) : rowArea.containsMouse ? Colors.surface : "transparent"
                border.width: focused ? 2 : 0
                border.color: Qt.alpha(Colors.accent, 0.8)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Text {
                        Layout.preferredWidth: 20
                        text: FileIcons.iconFor(row.modelData)
                        color: row.modelData.isDir ? Colors.accent : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 16
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (row.modelData.rel || row.modelData.name) + (row.modelData.git ? "  " + FileIcons.glyph("branch") : "")
                        elide: Text.ElideMiddle
                        color: row.modelData.hidden && !row.selected ? Colors.textMuted : Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                    }
                    Text {
                        Layout.preferredWidth: 110
                        text: root.formatDate(row.modelData.mtime)
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.preferredWidth: 80
                        horizontalAlignment: Text.AlignRight
                        text: row.modelData.isDir ? "" : root.formatSize(row.modelData.size)
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const p = mapToItem(root, mouse.x, mouse.y)
                            root.rightClicked(row.index, row.modelData, p.x, p.y)
                        } else root.clicked(row.index, mouse)
                    }
                    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) root.fm.activate(row.modelData) }
                }
            }
        }
    }

    component HeaderText: Text {
        color: Colors.textMuted
        font.family: Colors.fontFamily
        font.pixelSize: 10
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
    }
}
