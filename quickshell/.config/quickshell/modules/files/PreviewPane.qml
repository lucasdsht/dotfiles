pragma ComponentBehavior: Bound

import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

// What's under the cursor: image, the start of a text/code file, folder
// contents and size, or details. Several selected: a count.
Rectangle {
    id: root

    required property var fm

    color: Qt.alpha(Colors.surface, 0.35)

    readonly property var item: fm.selectedPaths.length > 1 ? null : fm.focusItem
    readonly property string kind: item ? FileIcons.kind(item) : ""
    readonly property bool isText: kind === "code" || kind === "text"

    property string textPreview: ""
    property string dirInfo: ""

    // The readers get their path here, from the new item itself: a binding on
    // `command` may not have updated yet when this runs, which made the
    // preview show the previously selected file.
    onItemChanged: {
        root.textPreview = ""
        root.dirInfo = ""
        textReader.running = false
        dirReader.running = false
        const it = root.item
        if (!it) return
        const k = FileIcons.kind(it)
        if (k === "code" || k === "text") {
            textReader.path = it.path
            textReader.running = true
        } else if (it.isDir) {
            dirReader.path = it.path
            dirReader.running = true
        }
    }

    // first 120 lines, only if it really is text
    Process {
        id: textReader
        property string path: ""
        command: ["bash", "-c",
            "case \"$(file -b --mime-encoding -- \"$1\")\" in binary) echo '(binary file)';; *) head -n 120 -- \"$1\" | cut -c1-200;; esac",
            "_", path]
        // ignore a result that arrives after the selection moved on
        stdout: StdioCollector {
            onStreamFinished: if (root.item && root.item.path === textReader.path) root.textPreview = this.text
        }
    }

    // "<items> items · <size>"
    Process {
        id: dirReader
        property string path: ""
        command: ["bash", "-c",
            "n=$(find \"$1\" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l); s=$(timeout 3 du -sh -- \"$1\" 2>/dev/null | cut -f1); " +
            "echo \"$n items${s:+ · $s}\"", "_", path]
        stdout: StdioCollector {
            onStreamFinished: if (root.item && root.item.path === dirReader.path) root.dirInfo = this.text.trim()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // nothing / several
        Item {
            visible: !root.item
            Layout.fillWidth: true
            Layout.fillHeight: true
            Text {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                text: root.fm.selectedPaths.length > 1
                    ? root.fm.selectedPaths.length + " items selected"
                    : "Select a file to preview"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
            }
        }

        // visual
        Rectangle {
            visible: !!root.item
            Layout.fillWidth: true
            Layout.preferredHeight: root.isText ? 0 : 180
            radius: 16
            color: Colors.surface
            clip: true

            Text {
                visible: root.kind !== "image" || img.status !== Image.Ready
                anchors.centerIn: parent
                text: root.item ? FileIcons.iconFor(root.item) : ""
                color: root.item && root.item.isDir ? Colors.accent : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 72
            }

            Image {
                id: img
                anchors.fill: parent
                anchors.margins: 6
                visible: root.kind === "image"
                source: root.kind === "image" ? "file://" + root.item.path : ""
                sourceSize.width: 560
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
        }

        // name + details
        ColumnLayout {
            visible: !!root.item
            Layout.fillWidth: true
            spacing: 3

            Text {
                Layout.fillWidth: true
                text: root.item ? root.item.name : ""
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 14
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: {
                    if (!root.item) return ""
                    const parts = []
                    if (root.item.isDir) parts.push(root.dirInfo || "…")
                    else if (root.item.size) parts.push(formatSize(root.item.size))
                    if (root.item.mtime) parts.push(Qt.formatDateTime(new Date(root.item.mtime * 1000), "d MMM yyyy, hh:mm"))
                    if (root.item.git) parts.push("git repo")
                    if (root.item.isLink) parts.push("symlink")
                    return parts.join("  ·  ")
                }
                wrapMode: Text.Wrap
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 11

                function formatSize(b) {
                    if (b < 1024) return b + " B"
                    const u = ["KB", "MB", "GB", "TB"]
                    let i = -1
                    do { b /= 1024; i++ } while (b >= 1024 && i < u.length - 1)
                    return (b < 10 ? b.toFixed(1) : Math.round(b)) + " " + u[i]
                }
            }
        }

        // text / code
        Rectangle {
            visible: root.isText
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: Colors.surface
            clip: true

            Flickable {
                anchors.fill: parent
                anchors.margins: 12
                contentWidth: width
                contentHeight: codeText.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    id: codeText
                    width: parent.width
                    text: root.textPreview
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 10
                    lineHeight: 1.15
                }
            }
        }

        Item { visible: !!root.item && !root.isText; Layout.fillHeight: true }
    }
}
