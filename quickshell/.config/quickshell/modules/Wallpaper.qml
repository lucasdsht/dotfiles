pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import "../components"
import "../theme"

// Sets the desktop wallpaper via the awww daemon (swww-compatible fork),
// and shows a click-to-pick grid of thumbnails from wallpaperDir.
PopupPanel {
    id: root

    edge: "center"
    panelWidth: 700
    panelHeight: 460
    panelNamespace: "quickshell:wallpaper"

    property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property string presetsDir: Quickshell.env("HOME") + "/.config/matugen/presets"
    property string current: ""
    property string activeScheme: ""
    property string activeTab: "wallpapers" // "wallpapers" | "colorschemes"

    property string schemeWallpaperDir: Quickshell.env("HOME") + "/.config/matugen/presets/wallpapers"

    readonly property var colorSchemes: [
        { id: "nord", label: "Nord", swatches: ["#2e3440", "#88c0d0", "#8fbcbb", "#b48ead"] },
        { id: "catppuccin-mocha", label: "Catppuccin Mocha", swatches: ["#1e1e2e", "#cba6f7", "#89b4fa", "#f5c2e7"] },
        { id: "gruvbox-dark", label: "Gruvbox Dark", swatches: ["#282828", "#fe8019", "#8ec07c", "#d3869b"] },
        { id: "tokyo-night", label: "Tokyo Night", swatches: ["#1a1b26", "#7aa2f7", "#7dcfff", "#bb9af7"] }
    ]

    function next() {
        picker.running = true
    }

    function shellQuote(str) {
        return "'" + str.replace(/'/g, "'\\''") + "'"
    }

    function set(path) {
        root.current = path
        root.activeScheme = ""
        const quoted = shellQuote(path)
        Quickshell.execDetached([
            "bash", "-c",
            "awww img " + quoted + " --transition-type wipe && " +
            "matugen image " + quoted + " --source-color-index 0"
        ])
    }

    function applyScheme(id) {
        root.activeScheme = id
        root.current = ""
        const jsonPath = shellQuote(root.presetsDir + "/" + id + ".json")
        const wallpaperPath = shellQuote(root.schemeWallpaperDir + "/" + id + ".png")
        Quickshell.execDetached([
            "bash", "-c",
            "awww img " + wallpaperPath + " --transition-type wipe && " +
            "matugen json " + jsonPath
        ])
    }

    // awww-daemon exits harmlessly if one is already running for this session
    Component.onCompleted: Quickshell.execDetached(["awww-daemon"])

    Process {
        id: picker
        command: [
            "bash", "-c",
            "find \"" + root.wallpaperDir + "\" -maxdepth 1 -type f " +
            "\\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | shuf -n1"
        ]

        stdout: StdioCollector {
            id: collector
            onStreamFinished: {
                const path = collector.text.trim()
                if (path.length > 0) root.set(path)
            }
        }
    }

    FolderListModel {
        id: folderModel
        folder: "file://" + root.wallpaperDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { id: "wallpapers", label: "Wallpapers" },
                    { id: "colorschemes", label: "Colorschemes" }
                ]

                delegate: Rectangle {
                    id: tabDelegate
                    required property var modelData

                    Layout.preferredWidth: tabLabel.implicitWidth + 24
                    Layout.preferredHeight: 34
                    radius: Colors.radiusSmall
                    color: root.activeTab === modelData.id ? Colors.accent
                         : tabArea.containsMouse ? Colors.surfaceAlt : "transparent"

                    Text {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: tabDelegate.modelData.label
                        color: root.activeTab === tabDelegate.modelData.id ? Colors.background : Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.bold: root.activeTab === tabDelegate.modelData.id
                    }

                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.activeTab = tabDelegate.modelData.id
                    }
                }
            }

            Item { Layout.fillWidth: true } // spacer

            Tile {
                visible: root.activeTab === "wallpapers"
                Layout.preferredWidth: 90
                Layout.preferredHeight: 34
                label: "Random"
                onClicked: root.next()
            }
        }

        GridView {
            id: grid
            visible: root.activeTab === "wallpapers"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: 160
            cellHeight: 100
            model: folderModel

            delegate: Item {
                id: delegateRoot
                required property string filePath

                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 6
                    radius: Colors.radiusSmall
                    color: Colors.surfaceAlt
                    border.width: delegateRoot.filePath === root.current ? 2 : Colors.borderWidth
                    border.color: delegateRoot.filePath === root.current ? Colors.accent : Colors.border
                    clip: true

                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: "file://" + delegateRoot.filePath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            root.set(delegateRoot.filePath)
                            root.hide()
                        }
                    }
                }
            }
        }

        GridView {
            id: schemeGrid
            visible: root.activeTab === "colorschemes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: 220
            cellHeight: 90
            model: root.colorSchemes

            delegate: Item {
                id: schemeDelegateRoot
                required property var modelData

                width: schemeGrid.cellWidth
                height: schemeGrid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 6
                    radius: Colors.radiusSmall
                    color: Colors.surfaceAlt
                    border.width: schemeDelegateRoot.modelData.id === root.activeScheme ? 2 : Colors.borderWidth
                    border.color: schemeDelegateRoot.modelData.id === root.activeScheme ? Colors.accent : Colors.border

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Text {
                            text: schemeDelegateRoot.modelData.label
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                        }

                        RowLayout {
                            spacing: 6

                            Repeater {
                                model: schemeDelegateRoot.modelData.swatches

                                delegate: Rectangle {
                                    required property string modelData

                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    radius: 4
                                    color: modelData
                                    border.width: 1
                                    border.color: Colors.border
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.applyScheme(schemeDelegateRoot.modelData.id)
                    }
                }
            }
        }
    }
}
