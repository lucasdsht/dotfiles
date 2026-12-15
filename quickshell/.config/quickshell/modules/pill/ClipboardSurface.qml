pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

// Clipboard history (cliphist) inside the pill.
// Type to filter, up/down to move, Enter copies the entry back to the
// clipboard, Shift+Delete removes it, Esc closes. Images get thumbnails.
//
// Also runs the watchers that record everything copied, so nothing needs to
// be added to Hyprland's autostart. Needs: cliphist, wl-clipboard.
Item {
    id: root

    signal done()

    implicitWidth: 480
    implicitHeight: 14 + 40 + 10 + listHeight + 14

    readonly property int maxListHeight: 380
    readonly property int listHeight: entries.length === 0
        ? 64 : Math.min(maxListHeight, list.contentHeight)

    property var all: []          // [{ line, id, text, image }]
    property string query: ""
    property int selectedIndex: 0
    property bool available: true // false if cliphist isn't installed

    readonly property string thumbDir:
        (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/quickshell/clipboard"

    readonly property var entries: {
        const q = root.query.trim().toLowerCase()
        return q.length === 0 ? root.all
             : root.all.filter(e => !e.image && e.text.toLowerCase().includes(q))
    }
    onEntriesChanged: root.selectedIndex = Math.min(root.selectedIndex, Math.max(0, root.entries.length - 1))

    function reset() {
        input.text = ""
        root.selectedIndex = 0
        lister.running = true
        input.forceActiveFocus()
    }

    // ---------- recording ----------
    // One watcher per type, as cliphist recommends. If one dies or couldn't
    // start (e.g. not installed yet), it's retried every 10 s.
    Process {
        id: textWatcher
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
        running: true
    }
    Process {
        id: imageWatcher
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: true
    }
    Timer {
        interval: 10000
        repeat: true
        running: !textWatcher.running || !imageWatcher.running
        onTriggered: {
            if (!textWatcher.running) textWatcher.running = true
            if (!imageWatcher.running) imageWatcher.running = true
        }
    }

    // ---------- reading ----------
    // `cliphist list` prints "<id>\t<preview>", newest first.
    // Images preview as "[[ binary data 12 KiB png 800x600 ]]".
    Process {
        id: lister
        command: ["bash", "-c", "command -v cliphist >/dev/null || exit 127; cliphist list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of this.text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab < 0) continue
                    const text = line.slice(tab + 1)
                    const img = text.match(/^\[\[ binary data (.+?) (png|jpe?g|webp|bmp|gif) (\d+)x(\d+) \]\]$/)
                    out.push({
                        line: line,
                        id: line.slice(0, tab),
                        text: img ? "Image " + img[3] + "×" + img[4] + " · " + img[1] : text,
                        image: img ? img[2].replace("jpeg", "jpg") : ""
                    })
                }
                root.all = out
                root.available = true
            }
        }
        onExited: (code) => { if (code === 127) root.available = false }
    }

    function copy(entry) {
        if (!entry) return
        // decode by the full line, which cliphist accepts on stdin
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy", "_", entry.line])
        root.done()
    }

    function remove(entry) {
        if (!entry) return
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | cliphist delete", "_", entry.line])
        root.all = root.all.filter(e => e !== entry)
    }

    function wipe() {
        Quickshell.execDetached(["cliphist", "wipe"])
        root.all = []
    }

    // ---------- layout ----------
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 20
                color: Colors.surface

                Text {
                    id: icon
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: Icons.clipboard
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                }

                TextInput {
                    id: input
                    anchors.left: icon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: Colors.text
                    selectionColor: Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    clip: true
                    onTextChanged: { root.query = text; root.selectedIndex = 0 }

                    Keys.onDownPressed: root.selectedIndex = Math.min(root.selectedIndex + 1, root.entries.length - 1)
                    Keys.onUpPressed: root.selectedIndex = Math.max(root.selectedIndex - 1, 0)
                    Keys.onReturnPressed: root.copy(root.entries[root.selectedIndex])
                    Keys.onEnterPressed: root.copy(root.entries[root.selectedIndex])
                    Keys.onEscapePressed: root.done()
                    Keys.onDeletePressed: event => {
                        if (event.modifiers & Qt.ShiftModifier) root.remove(root.entries[root.selectedIndex])
                        else event.accepted = false
                    }

                    Text {
                        visible: input.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search clipboard"
                        color: Colors.textMuted
                        font: input.font
                    }
                }
            }

            Rectangle {
                visible: root.all.length > 0
                Layout.preferredWidth: clearLabel.implicitWidth + 28
                Layout.preferredHeight: 40
                radius: 20
                color: clearArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                Text {
                    id: clearLabel
                    anchors.centerIn: parent
                    text: "Clear"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                }
                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.wipe()
                }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: root.listHeight
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: root.entries
            currentIndex: root.selectedIndex
            highlightFollowsCurrentItem: false
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

            Text {
                anchors.centerIn: parent
                visible: root.entries.length === 0
                text: !root.available ? "cliphist isn't installed (sudo pacman -S cliphist wl-clipboard)"
                    : root.query.length > 0 ? "No match" : "Nothing copied yet"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: index === root.selectedIndex
                readonly property bool isImage: modelData.image !== ""
                readonly property string thumbPath: isImage
                    ? root.thumbDir + "/" + modelData.id + "." + modelData.image : ""

                width: list.width
                height: isImage ? 76 : 40
                radius: 12
                color: selected ? Qt.alpha(Colors.accent, 0.16) : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }

                // decode the image once into the cache for its thumbnail
                property string thumbSource: ""
                Process {
                    running: row.isImage
                    command: ["bash", "-c",
                        "mkdir -p \"$(dirname \"$2\")\" && { [ -s \"$2\" ] || printf '%s' \"$1\" | cliphist decode > \"$2\"; }",
                        "_", row.modelData.line, row.thumbPath]
                    onExited: code => { if (code === 0) row.thumbSource = "file://" + row.thumbPath }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 12

                    Item {
                        visible: row.isImage
                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 60

                        Image {
                            id: thumb
                            anchors.fill: parent
                            source: row.thumbSource
                            sourceSize.width: 192
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: false
                        }
                        Rectangle { id: thumbMask; anchors.fill: parent; radius: 8; visible: false; layer.enabled: true }
                        MultiEffect {
                            anchors.fill: parent
                            source: thumb
                            maskEnabled: true
                            maskSource: thumbMask
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.text
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                        color: row.selected ? Colors.text : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                    }

                    Text {
                        visible: row.selected
                        text: Icons.close
                        color: delArea.containsMouse ? Colors.danger : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 14
                        MouseArea {
                            id: delArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.remove(row.modelData)
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: 30
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = row.index
                    onClicked: root.copy(row.modelData)
                }
            }
        }
    }
}
