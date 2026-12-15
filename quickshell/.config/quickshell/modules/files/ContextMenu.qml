pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../theme"

// Right-click menu. On a file/folder: open, terminal, nvim, copy path,
// rename, copy, cut, trash. On the background: paste, new folder, terminal.
Item {
    id: root

    required property var fm
    signal closed()
    signal rename(var item)
    signal newFolder()

    anchors.fill: parent
    visible: false

    property var item: null
    property point at: Qt.point(0, 0)

    function openAt(item, pos) {
        root.item = item
        root.at = pos
        root.visible = true
    }
    function close() { root.visible = false; root.closed() }

    readonly property bool inTrash: fm.cwd.startsWith(fm.trashDir)
    readonly property int count: fm.selectedPaths.length

    readonly property var actions: {
        const a = []
        if (root.item) {
            a.push({ label: root.item.isDir ? "Open" : "Open", key: "Enter", run: () => root.fm.activate(root.item) })
            if (root.item.isDir) a.push({ label: "Open terminal here", key: "Ctrl+T", run: () => root.fm.terminalHere() })
            a.push({ label: "Open in Neovim", key: "", run: () => root.fm.openInNvim(root.item) })
            a.push({ sep: true })
            a.push({ label: "Copy path", key: "", run: () => root.fm.copyPath() })
            if (root.count <= 1) a.push({ label: "Rename", key: "F2", run: () => root.rename(root.item) })
            a.push({ label: "Copy", key: "Ctrl+C", run: () => root.fm.copySel("copy") })
            a.push({ label: "Cut", key: "Ctrl+X", run: () => root.fm.copySel("cut") })
            if (!root.inTrash) {
                a.push({ sep: true })
                a.push({ label: root.count > 1 ? "Move " + root.count + " to trash" : "Move to trash",
                         key: "Del", danger: true, run: () => root.fm.trash() })
            }
        } else {
            if (root.fm.clip.paths.length > 0)
                a.push({ label: "Paste " + root.fm.clip.paths.length + (root.fm.clip.paths.length === 1 ? " item" : " items"),
                         key: "Ctrl+V", run: () => root.fm.paste() })
            a.push({ label: "New folder", key: "Ctrl+Shift+N", run: () => root.newFolder() })
            a.push({ label: "Open terminal here", key: "Ctrl+T", run: () => root.fm.terminalHere() })
            a.push({ label: "Open folder in Neovim", key: "", run: () => root.fm.openInNvim(null) })
            a.push({ label: "Copy path", key: "", run: () => root.fm.copyPath() })
            if (root.inTrash) {
                a.push({ sep: true })
                a.push({ label: "Empty trash", key: "", danger: true, run: () => root.fm.emptyTrash() })
            }
        }
        return a
    }

    // click anywhere else closes
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.close()
    }

    Rectangle {
        id: card
        x: Math.min(root.at.x, root.width - width - 8)
        y: Math.min(root.at.y, root.height - height - 8)
        width: 240
        height: col.implicitHeight + 12
        radius: 16
        color: Colors.surface
        border.width: 1
        border.color: Qt.alpha(Colors.border, 0.6)

        // small open animation
        scale: root.visible ? 1 : 0.96
        opacity: root.visible ? 1 : 0
        transformOrigin: Item.TopLeft
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6

            Repeater {
                model: root.actions

                delegate: Item {
                    id: entry
                    required property var modelData
                    width: col.width
                    height: modelData.sep ? 9 : 32

                    Rectangle {
                        visible: !!entry.modelData.sep
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Qt.alpha(Colors.border, 0.5)
                    }

                    Rectangle {
                        visible: !entry.modelData.sep
                        anchors.fill: parent
                        radius: 10
                        color: entryArea.containsMouse
                            ? (entry.modelData.danger ? Qt.alpha(Colors.danger, 0.2) : Colors.surfaceAlt)
                            : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            Text {
                                Layout.fillWidth: true
                                text: entry.modelData.label || ""
                                color: entry.modelData.danger ? Colors.danger : Colors.text
                                font.family: Colors.fontFamily
                                font.pixelSize: 12
                            }
                            Text {
                                text: entry.modelData.key || ""
                                color: Colors.textMuted
                                font.family: Colors.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: entryArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const run = entry.modelData.run
                                root.close()
                                run()
                            }
                        }
                    }
                }
            }
        }
    }
}
