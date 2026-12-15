import QtQuick
import QtQuick.Layouts
import "../../theme"

// Item count, selection, clipboard state, free space, and short messages.
Rectangle {
    id: root

    required property var fm

    implicitHeight: 30
    color: "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        spacing: 16

        Text {
            text: {
                const n = root.fm.shown.length
                const s = root.fm.selectedPaths.length
                let t = n + (n === 1 ? " item" : " items")
                if (root.fm.recursive && root.fm.query.length >= 2) t += " found"
                if (s > 0) t += "  ·  " + s + " selected"
                return t
            }
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 11
        }

        Text {
            visible: root.fm.clip.paths.length > 0
            text: (root.fm.clip.mode === "cut" ? "cut " : "copied ") + root.fm.clip.paths.length + " · Ctrl+V to paste"
            color: Colors.accent
            font.family: Colors.fontFamily
            font.pixelSize: 11
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: root.fm.status !== ""
            text: root.fm.status
            color: root.fm.status.startsWith("Failed") ? Colors.danger : Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 11
        }

        Text {
            visible: root.fm.freeSpace !== ""
            text: root.fm.freeSpace + " free"
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 11
        }
    }
}
