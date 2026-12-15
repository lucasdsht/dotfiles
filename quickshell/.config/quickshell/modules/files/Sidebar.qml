pragma ComponentBehavior: Bound

import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

// Places (only the folders that exist), dev folders, and the trash.
Rectangle {
    id: root

    required property var fm

    color: Qt.alpha(Colors.surface, 0.35)

    readonly property var candidates: [
        { section: "Places", label: "Home",      path: fm.home,                icon: "home" },
        { section: "Places", label: "Desktop",   path: fm.home + "/Desktop",   icon: "desktop" },
        { section: "Places", label: "Documents", path: fm.home + "/Documents", icon: "documents" },
        { section: "Places", label: "Downloads", path: fm.home + "/Downloads", icon: "downloads" },
        { section: "Places", label: "Pictures",  path: fm.home + "/Pictures",  icon: "pictures" },
        { section: "Places", label: "Music",     path: fm.home + "/Music",     icon: "music" },
        { section: "Places", label: "Videos",    path: fm.home + "/Videos",    icon: "videos" },
        { section: "Dev", label: "dotfiles",  path: fm.home + "/dotfiles",  icon: "dev" },
        { section: "Dev", label: "dev",       path: fm.home + "/dev",       icon: "dev" },
        { section: "Dev", label: "Projects",  path: fm.home + "/Projects",  icon: "dev" },
        { section: "Dev", label: "projects",  path: fm.home + "/projects",  icon: "dev" },
        { section: "Dev", label: "code",      path: fm.home + "/code",      icon: "dev" },
        { section: "Dev", label: "src",       path: fm.home + "/src",       icon: "dev" },
        { section: "Dev", label: "repos",     path: fm.home + "/repos",     icon: "dev" },
        { section: "Dev", label: ".config",   path: fm.home + "/.config",   icon: "dev" }
    ]
    property var existing: []   // paths that exist

    readonly property var places: candidates.filter(c => existing.includes(c.path))

    Process {
        running: true
        command: ["bash", "-c", "for p in \"$@\"; do [ -d \"$p\" ] && echo \"$p\"; done", "_"]
                 .concat(root.candidates.map(c => c.path))
        stdout: StdioCollector { onStreamFinished: root.existing = this.text.split("\n").filter(s => s) }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 10
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 2

            Repeater {
                model: ["Places", "Dev"]

                delegate: ColumnLayout {
                    id: section
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        visible: root.places.some(p => p.section === section.modelData)
                        Layout.topMargin: 10
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: section.modelData.toUpperCase()
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 10
                        font.letterSpacing: 1
                    }

                    Repeater {
                        model: root.places.filter(p => p.section === section.modelData)
                        delegate: Entry {
                            required property var modelData
                            Layout.fillWidth: true
                            label: modelData.label
                            icon: FileIcons.glyph(modelData.icon)
                            active: root.fm.cwd === modelData.path
                            onClicked: root.fm.navigate(modelData.path)
                        }
                    }
                }
            }

            Item { Layout.preferredHeight: 10 }

            Entry {
                Layout.fillWidth: true
                label: "Trash"
                icon: FileIcons.glyph("trash")
                active: root.fm.cwd === root.fm.trashDir
                onClicked: root.fm.navigate(root.fm.trashDir)
            }
        }
    }

    component Entry: Rectangle {
        id: entry
        property string label
        property string icon
        property bool active: false
        signal clicked()

        implicitHeight: 34
        radius: 17
        color: active ? Qt.alpha(Colors.accent, 0.18) : area.containsMouse ? Colors.surface : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10
            Text {
                text: entry.icon
                color: entry.active ? Colors.accent : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 15
            }
            Text {
                Layout.fillWidth: true
                text: entry.label
                elide: Text.ElideRight
                color: entry.active ? Colors.text : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
                font.bold: entry.active
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: entry.clicked()
        }
    }
}
