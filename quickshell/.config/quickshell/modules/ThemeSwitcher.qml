pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

// Theme picker. Every card is a small mockup painted in that theme's colors.
// Hovering (or arrow keys) previews the theme on the whole shell; click or
// Enter applies it everywhere through matugen; Esc or clicking away reverts.
//
// Cards: "From wallpaper" (colors of the current wallpaper) + every
// ~/.config/matugen/presets/*.json, so dropping a new preset file there adds a card.
PopupPanel {
    id: root

    edge: "center"
    panelWidth: 648
    panelHeight: 520
    dimBackdrop: true
    keyboardExclusive: true
    panelNamespace: "quickshell:themes"

    // Wallpaper module: applying a card goes through its set()/applyScheme()
    required property var wallpaper

    readonly property string presetsDir: Quickshell.env("HOME") + "/.config/matugen/presets"
    readonly property int columns: 3

    property var presets: []          // [{ id, label, theme }]
    property string wallpaperPath: ""
    property var wallpaperTheme: null
    property int selectedIndex: -1
    property bool applying: false

    readonly property var items: [{
        id: "wallpaper",
        label: "From wallpaper",
        theme: root.wallpaperTheme
    }].concat(root.presets)

    function prettyName(id) {
        return id.split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ")
    }

    function isActive(t) {
        const c = Colors.committed
        if (!t || !c.background || !c.accent) return false
        return t.background.toLowerCase() === c.background.toLowerCase()
            && t.accent.toLowerCase() === c.accent.toLowerCase()
    }

    function select(i) {
        if (i < 0 || i >= root.items.length) return
        root.selectedIndex = i
        Colors.preview(root.items[i].theme)
    }

    function applyItem(i) {
        const item = root.items[i]
        if (!item || !item.theme) return
        // Keep the preview on screen until matugen's theme.json replaces it,
        // so closing the panel doesn't flash back to the old theme.
        root.applying = true
        safety.restart()
        if (item.id === "wallpaper") root.wallpaper.set(root.wallpaperPath)
        else root.wallpaper.applyScheme(item.id)
        root.hide()
    }

    onVisibleChanged: {
        if (root.visible) {
            root.selectedIndex = -1
            presetReader.running = true
            wallpaperQuery.running = true
            keyHandler.forceActiveFocus()
        } else if (!root.applying) {
            Colors.endPreview()
        }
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
            "_", root.presetsDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of this.text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab < 0) continue
                    const id = line.slice(0, tab)
                    try {
                        const theme = Colors.fromMatugen(JSON.parse(line.slice(tab + 1)))
                        if (theme) out.push({ id: id, label: root.prettyName(id), theme: theme })
                    } catch (e) {
                        console.warn("ThemeSwitcher: bad preset", id, e)
                    }
                }
                root.presets = out
            }
        }
    }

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

    // Colors matugen would generate for the wallpaper, without writing anything
    Process {
        id: wallpaperColors
        command: ["matugen", "image", root.wallpaperPath, "--source-color-index", "0",
                  "--dry-run", "--json", "hex"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.wallpaperTheme = Colors.fromMatugen(JSON.parse(this.text))
                } catch (e) {
                    console.warn("ThemeSwitcher: couldn't read wallpaper colors", e)
                }
            }
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: root.hide()
        Keys.onReturnPressed: root.applyItem(root.selectedIndex)
        Keys.onEnterPressed: root.applyItem(root.selectedIndex)
        Keys.onLeftPressed: root.select(Math.max(0, root.selectedIndex - 1))
        Keys.onRightPressed: root.select(Math.min(root.items.length - 1, root.selectedIndex + 1))
        Keys.onUpPressed: root.select(Math.max(0, root.selectedIndex - root.columns))
        Keys.onDownPressed: root.select(root.selectedIndex < 0 ? 0
                              : Math.min(root.items.length - 1, root.selectedIndex + root.columns))

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Themes"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                SectionLabel {
                    text: "hover to preview · click to apply · esc to cancel"
                }
            }

            GridLayout {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: root.columns
                rowSpacing: 12
                columnSpacing: 12

                // Leaving the grid entirely ends the hover preview
                HoverHandler {
                    onHoveredChanged: if (!hovered && !root.applying) {
                        root.selectedIndex = -1
                        Colors.endPreview()
                    }
                }

                Repeater {
                    model: root.items

                    delegate: ThemeCard {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 196
                        Layout.alignment: Qt.AlignTop

                        label: modelData.label
                        theme: modelData.theme
                        selected: index === root.selectedIndex
                        active: root.isActive(modelData.theme)

                        onHovered: root.select(index)
                        onClicked: root.applyItem(index)
                    }
                }

                Item { Layout.fillHeight: true; Layout.columnSpan: root.columns }
            }
        }
    }

    component ThemeCard: Rectangle {
        id: card

        property string label
        property var theme
        property bool selected
        property bool active

        signal hovered()
        signal clicked()

        readonly property bool ready: !!theme

        radius: Colors.radius
        color: Colors.surfaceAlt
        border.width: selected || active ? 2 : Colors.borderWidth
        border.color: selected ? Colors.text : active ? Colors.accent : Colors.border
        scale: selected ? 1.03 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // Mockup: desktop background, a window, a title bar, text, a button
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Colors.radiusSmall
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
                    anchors.margins: 12
                    anchors.topMargin: 14
                    radius: 6
                    color: card.ready ? card.theme.surface : "transparent"
                    border.width: 1
                    border.color: card.ready ? card.theme.border : "transparent"
                    clip: true

                    Rectangle {
                        id: titleBar
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
                        height: 16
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
                                    width: 6; height: 6; radius: 3
                                    color: modelData
                                }
                            }
                        }
                    }

                    Column {
                        anchors { top: titleBar.bottom; left: parent.left; right: parent.right; margins: 9 }
                        spacing: 5

                        Rectangle { width: parent.width * 0.7; height: 5; radius: 2.5
                                    color: card.ready ? card.theme.text : "transparent" }
                        Rectangle { width: parent.width * 0.5; height: 5; radius: 2.5
                                    color: card.ready ? card.theme.textMuted : "transparent" }
                        Rectangle { width: parent.width * 0.6; height: 5; radius: 2.5
                                    color: card.ready ? card.theme.textMuted : "transparent" }
                    }

                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
                        width: 34; height: 12; radius: 6
                        color: card.ready ? card.theme.accent : "transparent"
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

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
                        width: 12; height: 12; radius: 6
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
