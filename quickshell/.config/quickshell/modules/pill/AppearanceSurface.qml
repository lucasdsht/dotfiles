pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt.labs.folderlistmodel
import "../../theme"

// Wallpapers and themes in one pill surface, as two tabs.
//   Wallpapers: thumbnails of ~/Pictures/Wallpapers; picking one also
//               recolors everything from it (matugen).
//   Themes:     "From wallpaper" + the ~/.config/matugen/presets/*.json of
//               the chosen mode (Dark / Light toggle, or L), each drawn as a
//               small mockup in its colors. Hover or arrow keys preview it on
//               the shell, click / Enter applies it.
// Tab switches tabs, Esc closes (and drops any preview).
Item {
    id: root

    required property var wallpaper    // the Wallpaper service
    property bool shown: false

    signal done()

    property string tab: "wallpapers"  // "wallpapers" | "themes"
    property int selectedIndex: -1

    readonly property int columns: 3
    readonly property int cellW: 196
    readonly property int wallCellH: 126
    readonly property int themeCellH: 176
    readonly property int maxRows: 3

    readonly property int itemCount: tab === "wallpapers" ? folderModel.count : themeItems.length
    readonly property int rows: Math.max(1, Math.min(maxRows, Math.ceil(itemCount / columns)))
    readonly property int gridH: rows * (tab === "wallpapers" ? wallCellH : themeCellH)

    implicitWidth: columns * cellW + 28
    implicitHeight: 14 + 34 + 12 + gridH + 14

    function reset(tabName) {
        root.tab = tabName || root.tab
        root.selectedIndex = -1
        root.applying = false
        root.light = root.wallpaper.currentMode() === "light"
        presetReader.running = true
        wallpaperQuery.running = true
        keys.forceActiveFocus()
    }

    onTabChanged: { root.selectedIndex = -1; if (!root.applying) Colors.endPreview() }
    onShownChanged: if (!root.shown && !root.applying) Colors.endPreview()

    // ---------- wallpapers ----------
    FolderListModel {
        id: folderModel
        folder: "file://" + root.wallpaper.wallpaperDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    // The wallpaper on screen now (awww knows even if we didn't set it)
    property string wallpaperPath: ""
    Process {
        id: wallpaperQuery
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/image: (.+)$/m)
                if (!m) return
                const path = m[1].trim()
                if (path === root.wallpaperPath && root.wallpaperTheme) return
                root.wallpaperPath = path
                wallpaperColors.running = true
            }
        }
    }

    function pickWallpaper(i) {
        const path = folderModel.get(i, "filePath")
        if (!path) return
        root.wallpaperPath = path
        root.wallpaper.set(path)
        root.done()
    }

    // ---------- themes ----------
    property var presets: []
    property var wallpaperTheme: null
    property bool applying: false
    property bool light: false          // which themes are listed
    readonly property string mode: light ? "light" : "dark"

    readonly property var themeItems: [{ id: "wallpaper", label: "From wallpaper", theme: root.wallpaperTheme }]
                                      .concat(root.presets.filter(p => p.mode === root.mode))

    onLightChanged: {
        root.selectedIndex = -1
        if (!root.applying) Colors.endPreview()
        root.wallpaperTheme = null
        if (root.wallpaperPath !== "") { wallpaperColors.running = false; wallpaperColors.running = true }
    }

    function prettyName(id) {
        return id.split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ")
    }

    function isActiveTheme(t) {
        const c = Colors.committed
        if (!t || !c.background || !c.accent) return false
        return t.background.toLowerCase() === c.background.toLowerCase()
            && t.accent.toLowerCase() === c.accent.toLowerCase()
    }

    function applyTheme(i) {
        const item = root.themeItems[i]
        if (!item || !item.theme) return
        // Keep the preview until matugen's theme.json replaces it, so closing
        // doesn't flash back to the old colors.
        root.applying = true
        safety.restart()
        if (item.id === "wallpaper") root.wallpaper.set(root.wallpaperPath, root.mode)
        else root.wallpaper.applyScheme(item.id)
        root.done()
    }

    // If matugen never writes theme.json (error), don't stay stuck on a preview
    Timer {
        id: safety
        interval: 5000
        onTriggered: { root.applying = false; Colors.endPreview() }
    }
    Connections {
        target: Colors
        function onCommittedChanged() { root.applying = false; safety.stop() }
    }

    // One line per preset: "<id>\t<json>"
    Process {
        id: presetReader
        command: ["bash", "-c",
            "for f in \"$1\"/*.json; do [ -f \"$f\" ] || continue; " +
            "printf '%s\\t' \"$(basename \"$f\" .json)\"; tr -d '\\n' < \"$f\"; echo; done",
            "_", root.wallpaper.presetsDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of this.text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab < 0) continue
                    const id = line.slice(0, tab)
                    try {
                        const json = JSON.parse(line.slice(tab + 1))
                        const theme = Colors.fromMatugen(json)
                        const mode = json.mode === "light" || json.is_dark_mode === false ? "light" : "dark"
                        if (theme) out.push({ id: id, label: root.prettyName(id), theme: theme, mode: mode })
                    } catch (e) {
                        console.warn("Appearance: bad preset", id, e)
                    }
                }
                root.presets = out
            }
        }
    }

    // Colors matugen would generate for the wallpaper, without writing anything
    Process {
        id: wallpaperColors
        command: ["matugen", "image", root.wallpaperPath, "-m", root.mode, "--source-color-index", "0",
                  "--dry-run", "--json", "hex"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.wallpaperTheme = Colors.fromMatugen(JSON.parse(this.text))
                } catch (e) {
                    console.warn("Appearance: couldn't read wallpaper colors", e)
                }
            }
        }
    }

    // ---------- keyboard ----------
    function select(i) {
        if (root.itemCount === 0) return
        i = Math.max(0, Math.min(root.itemCount - 1, i))
        root.selectedIndex = i
        if (root.tab === "themes") Colors.preview(root.themeItems[i].theme)
        else wallGrid.positionViewAtIndex(i, GridView.Contain)
    }
    function activate(i) {
        if (i < 0) return
        root.tab === "themes" ? root.applyTheme(i) : root.pickWallpaper(i)
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.done()
        Keys.onTabPressed: root.tab = root.tab === "wallpapers" ? "themes" : "wallpapers"
        Keys.onPressed: event => {
            if (event.key === Qt.Key_L && root.tab === "themes") { root.light = !root.light; event.accepted = true }
        }
        Keys.onReturnPressed: root.activate(root.selectedIndex)
        Keys.onEnterPressed: root.activate(root.selectedIndex)
        Keys.onLeftPressed: root.select(root.selectedIndex - 1)
        Keys.onRightPressed: root.select(root.selectedIndex + 1)
        Keys.onUpPressed: root.select(root.selectedIndex - root.columns)
        Keys.onDownPressed: root.select(root.selectedIndex < 0 ? 0 : root.selectedIndex + root.columns)
    }

    // ---------- layout ----------
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 6

            Repeater {
                model: [{ id: "wallpapers", label: "Wallpapers" }, { id: "themes", label: "Themes" }]
                delegate: Rectangle {
                    id: tabBtn
                    required property var modelData
                    readonly property bool current: root.tab === modelData.id
                    implicitWidth: tabLabel.implicitWidth + 28
                    implicitHeight: 32
                    radius: 16
                    color: current ? Colors.accent : tabArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Text {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: tabBtn.modelData.label
                        color: tabBtn.current ? Colors.background : Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.bold: tabBtn.current
                    }
                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.tab = tabBtn.modelData.id
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: root.tab === "themes"
                text: "hover to preview"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 11
            }

            // Dark / Light: which themes are listed, and how "From wallpaper" is made
            Rectangle {
                visible: root.tab === "themes"
                implicitWidth: modeRow.implicitWidth + 6
                implicitHeight: 32
                radius: 16
                color: Colors.surface
                Row {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 2
                    Repeater {
                        model: [{ light: false, label: "Dark", glyph: 0xF0594 },
                                { light: true, label: "Light", glyph: 0xF05A8 }]
                        delegate: Rectangle {
                            id: modeBtn
                            required property var modelData
                            readonly property bool current: root.light === modelData.light
                            width: modeLabel.implicitWidth + 36
                            height: 26
                            radius: 13
                            color: current ? Colors.accent : modeArea.containsMouse ? Colors.surfaceAlt : "transparent"
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String.fromCodePoint(modeBtn.modelData.glyph)
                                    color: modeBtn.current ? Colors.background : Colors.textMuted
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 13
                                }
                                Text {
                                    id: modeLabel
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modeBtn.modelData.label
                                    color: modeBtn.current ? Colors.background : Colors.text
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 12
                                    font.bold: modeBtn.current
                                }
                            }
                            MouseArea {
                                id: modeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.light = modeBtn.modelData.light
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.tab === "wallpapers"
                implicitWidth: randomLabel.implicitWidth + 28
                implicitHeight: 32
                radius: 16
                color: randomArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                Text {
                    id: randomLabel
                    anchors.centerIn: parent
                    text: "Random"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                }
                MouseArea {
                    id: randomArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.wallpaper.next(); root.done() }
                }
            }
        }

        // ---------- wallpaper grid ----------
        GridView {
            id: wallGrid
            visible: root.tab === "wallpapers"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: root.cellW
            cellHeight: root.wallCellH
            boundsBehavior: Flickable.StopAtBounds
            model: folderModel

            Text {
                anchors.centerIn: parent
                visible: folderModel.count === 0
                text: "No images in " + root.wallpaper.wallpaperDir
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
            }

            delegate: Item {
                id: wallCell
                required property string filePath
                required property int index
                readonly property bool current: filePath === root.wallpaperPath
                readonly property bool selected: index === root.selectedIndex

                width: wallGrid.cellWidth
                height: wallGrid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 14
                    color: Colors.surface
                    border.width: wallCell.current || wallCell.selected ? 2 : 0
                    border.color: wallCell.selected ? Colors.text : Colors.accent
                    scale: wallCell.selected ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    // rounded image: `clip` only cuts rectangles, so mask it
                    Item {
                        id: thumb
                        anchors.fill: parent
                        anchors.margins: wallCell.current || wallCell.selected ? 3 : 0

                        Image {
                            id: thumbImage
                            anchors.fill: parent
                            source: "file://" + wallCell.filePath
                            sourceSize.width: 400
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            visible: false
                        }
                        Rectangle {
                            id: thumbMask
                            anchors.fill: parent
                            radius: 11
                            visible: false
                            layer.enabled: true
                        }
                        MultiEffect {
                            anchors.fill: parent
                            source: thumbImage
                            maskEnabled: true
                            maskSource: thumbMask
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = wallCell.index
                        onClicked: root.pickWallpaper(wallCell.index)
                    }
                }
            }
        }

        // ---------- theme grid ----------
        GridView {
            id: themeGrid
            visible: root.tab === "themes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: root.cellW
            cellHeight: root.themeCellH
            boundsBehavior: Flickable.StopAtBounds
            model: root.themeItems

            // Leaving the grid ends the hover preview
            HoverHandler {
                onHoveredChanged: if (!hovered && !root.applying) {
                    root.selectedIndex = -1
                    Colors.endPreview()
                }
            }

            delegate: Item {
                id: themeCell
                required property var modelData
                required property int index
                width: themeGrid.cellWidth
                height: themeGrid.cellHeight

                ThemeCard {
                    anchors.fill: parent
                    anchors.margins: 5
                    label: themeCell.modelData.label
                    theme: themeCell.modelData.theme
                    selected: themeCell.index === root.selectedIndex
                    active: root.isActiveTheme(themeCell.modelData.theme)
                    onHovered: root.select(themeCell.index)
                    onClicked: root.applyTheme(themeCell.index)
                }
            }
        }
    }

    // A small mockup painted in the theme: desktop, window, title bar, text, button
    component ThemeCard: Rectangle {
        id: card

        property string label
        property var theme
        property bool selected
        property bool active

        signal hovered()
        signal clicked()

        readonly property bool ready: !!theme

        radius: 16
        color: Colors.surface
        border.width: selected || active ? 2 : 0
        border.color: selected ? Colors.text : Colors.accent
        scale: selected ? 1.03 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 10
                color: card.ready ? card.theme.background : Colors.background
                clip: true

                Text {
                    visible: !card.ready
                    anchors.centerIn: parent
                    text: "reading colors…"
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 11
                }

                Rectangle {
                    visible: card.ready
                    anchors.fill: parent
                    anchors.margins: 10
                    anchors.topMargin: 12
                    radius: 6
                    color: card.ready ? card.theme.surface : "transparent"
                    border.width: 1
                    border.color: card.ready ? card.theme.border : "transparent"
                    clip: true

                    Rectangle {
                        id: titleBar
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
                        height: 14
                        topLeftRadius: 5
                        topRightRadius: 5
                        color: card.ready ? card.theme.surfaceAlt : "transparent"
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            spacing: 4
                            Repeater {
                                model: card.ready ? [card.theme.danger, card.theme.warning, card.theme.success] : []
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 5; height: 5; radius: 2.5
                                    color: modelData
                                }
                            }
                        }
                    }

                    Column {
                        anchors { top: titleBar.bottom; left: parent.left; right: parent.right; margins: 8 }
                        spacing: 5
                        Rectangle { width: parent.width * 0.7; height: 4; radius: 2
                                    color: card.ready ? card.theme.text : "transparent" }
                        Rectangle { width: parent.width * 0.5; height: 4; radius: 2
                                    color: card.ready ? card.theme.textMuted : "transparent" }
                    }

                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 7 }
                        width: 30; height: 10; radius: 5
                        color: card.ready ? card.theme.accent : "transparent"
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 2
                spacing: 5
                Text {
                    Layout.fillWidth: true
                    text: card.label
                    elide: Text.ElideRight
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.bold: card.active
                }
                Repeater {
                    model: card.ready ? [card.theme.background, card.theme.surface, card.theme.accent, card.theme.text] : []
                    delegate: Rectangle {
                        required property string modelData
                        width: 10; height: 10; radius: 5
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
            cursorShape: Qt.PointingHandCursor
            onEntered: card.hovered()
            onClicked: card.clicked()
        }
    }
}
