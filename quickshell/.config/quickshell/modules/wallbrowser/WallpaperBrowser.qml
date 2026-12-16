pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

// The wallpaper browser window (Super+Shift+W): wallpapers from Wallhaven and
// GitHub collections, themed like the pill. A normal Hyprland window, like
// the file manager. Fetching is done by scripts/wallpapers-online.py.
//
// Layout: sources | search + filters, grid, pages | preview + actions.
// Keys: arrows move · Enter set wallpaper · Ctrl+F search
//       PageUp / PageDown pages · Ctrl+R reload · Esc close
FloatingWindow {
    id: win

    required property var wallpaper     // the Wallpaper service

    title: "Wallpapers"
    visible: false
    color: Colors.background
    implicitWidth: 1180
    implicitHeight: 720
    minimumSize: Qt.size(820, 480)

    readonly property string script: Quickshell.shellDir + "/scripts/wallpapers-online.py"
    readonly property int pageSize: 24

    // Edit to add GitHub collections ("owner/repo": any repo of images)
    readonly property var sources: [
        { kind: "wallhaven", id: "toplist",    label: "Top this month", icon: 0xF04CE },
        { kind: "wallhaven", id: "date_added", label: "Latest",         icon: 0xF0150 },
        { kind: "wallhaven", id: "random",     label: "Random",         icon: 0xF049D },
        { kind: "github", id: "orangci/walls-catppuccin-mocha", label: "Catppuccin Mocha" },
        { kind: "github", id: "zhichaoh/catppuccin-wallpapers", label: "Catppuccin" },
        { kind: "github", id: "AngelJumbo/gruvbox-wallpapers",  label: "Gruvbox" },
        { kind: "github", id: "linuxdotexe/nordic-wallpapers",  label: "Nordic" },
        { kind: "github", id: "dharmx/walls",                   label: "dharmx/walls" },
        { kind: "github", id: "mylinuxforwork/wallpaper",       label: "ML4W" }
    ]

    // ---------- state ----------
    property var source: sources[0]
    property string query: ""            // Wallhaven: search · GitHub: name filter
    property bool matchTheme: false      // Wallhaven: close to the theme's accent
    property string folder: ""           // GitHub: one folder, or all
    property int page: 1
    property int lastPage: 1
    property var items: []               // what the grid shows
    property var githubAll: []           // every image of the GitHub source
    property var githubFolders: []
    property bool loading: false
    property string error: ""
    property int current: -1             // grid selection
    property string status: ""           // transient message
    property string busyAction: ""       // a download in progress
    property var presets: []             // preset ids, for "Use for theme"

    readonly property var selectedItem: current >= 0 && current < items.length ? items[current] : null
    readonly property bool isGithub: source.kind === "github"

    // GitHub: filter + page locally
    readonly property var githubShown: {
        const q = win.query.toLowerCase()
        return win.githubAll.filter(i => (win.folder === "" || i.folder === win.folder)
                                         && (q === "" || i.name.toLowerCase().includes(q)))
    }

    function open() {
        win.visible = true
        if (win.items.length === 0 && !win.loading) win.reload()
        grid.forceActiveFocus()
    }

    function pickSource(s) {
        win.source = s
        win.page = 1
        win.folder = ""
        win.query = ""
        search.text = ""
        win.githubAll = []
        win.githubFolders = []
        win.reload()
    }

    function goPage(p) {
        if (p < 1 || p > win.lastPage || p === win.page) return
        win.page = p
        if (win.isGithub) win.showGithubPage()
        else win.reload()
    }

    function reload() {
        win.error = ""
        win.current = -1
        win.loading = true
        if (win.isGithub) {
            fetcher.key = "github " + win.source.id
            fetcher.command = ["python3", win.script, "github", win.source.id]
        } else {
            fetcher.key = ["wallhaven", win.source.id, win.query, win.page, win.matchTheme].join(" ")
            fetcher.command = ["python3", win.script, "wallhaven", win.query, win.source.id, String(win.page),
                               win.matchTheme ? String(Colors.accent) : ""]
        }
        fetcher.running = false
        fetcher.running = true
    }

    function showGithubPage() {
        const all = win.githubShown
        win.lastPage = Math.max(1, Math.ceil(all.length / win.pageSize))
        win.page = Math.min(win.page, win.lastPage)
        win.items = all.slice((win.page - 1) * win.pageSize, win.page * win.pageSize)
        win.current = win.items.length > 0 ? 0 : -1
    }
    onGithubShownChanged: if (win.isGithub && win.githubAll.length > 0) { win.page = 1; win.showGithubPage() }

    // Download the selected image, then: "set" | "theme" | "save" | "preset:<id>"
    function act(action) {
        const it = win.selectedItem
        if (!it || win.busyAction !== "") return
        win.busyAction = action
        win.status = "Downloading " + it.name + "…"
        downloader.action = action
        downloader.command = ["python3", win.script, "download", it.url, it.file || it.name]
        downloader.running = true
    }

    function prettyPreset(id) {
        return id.split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ")
    }

    Process {
        id: fetcher
        property string key: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const startedFor = fetcher.key
                let d
                try { d = JSON.parse(this.text) } catch (e) { return }   // stopped for a newer request
                const now = win.isGithub ? "github " + win.source.id
                          : ["wallhaven", win.source.id, win.query, win.page, win.matchTheme].join(" ")
                if (startedFor !== now) return
                win.loading = false
                if (d.error) { win.error = d.error; win.items = []; return }
                if (win.isGithub) {
                    win.githubAll = d.items
                    win.githubFolders = d.folders
                    win.page = 1
                    win.showGithubPage()
                } else {
                    win.items = d.items
                    win.lastPage = d.lastPage || 1
                    win.current = d.items.length > 0 ? 0 : -1
                }
            }
        }
    }

    Process {
        id: downloader
        property string action: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const action = downloader.action
                win.busyAction = ""
                let d
                try { d = JSON.parse(this.text) } catch (e) { win.status = "Download failed"; return }
                if (d.error) { win.status = "Download failed: " + d.error; return }
                const shortPath = d.path.replace(Quickshell.env("HOME"), "~")
                if (action === "set") {
                    win.wallpaper.setImage(d.path)
                    win.status = "Wallpaper set, colors kept · " + shortPath
                } else if (action === "theme") {
                    win.wallpaper.set(d.path)
                    win.status = "Wallpaper set, theme made from it · " + shortPath
                } else if (action.startsWith("preset:")) {
                    const id = action.slice(7)
                    win.wallpaper.useForScheme(id, d.path)
                    win.status = "Now the wallpaper of " + win.prettyPreset(id) + " (applied)"
                } else {
                    win.status = "Saved to " + shortPath
                }
            }
        }
    }

    // preset ids for "Use for theme"
    Process {
        id: presetLister
        running: true
        command: ["bash", "-c", "for f in \"$1\"/*.json; do basename \"$f\" .json; done", "_", win.wallpaper.presetsDir]
        stdout: StdioCollector { onStreamFinished: win.presets = this.text.split("\n").filter(s => s) }
    }

    Timer { id: statusClear; interval: 6000; onTriggered: win.status = "" }
    onStatusChanged: if (win.status !== "" && win.busyAction === "") statusClear.restart()

    // ---------- layout ----------
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            if (ctrl && event.key === Qt.Key_F) { search.forceActiveFocus(); search.selectAll(); event.accepted = true }
            else if (ctrl && event.key === Qt.Key_R) { win.reload(); event.accepted = true }
            else if (event.key === Qt.Key_PageDown) { win.goPage(win.page + 1); event.accepted = true }
            else if (event.key === Qt.Key_PageUp) { win.goPage(win.page - 1); event.accepted = true }
            else if (event.key === Qt.Key_Escape) { win.visible = false; event.accepted = true }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ----- sources -----
            Rectangle {
                Layout.preferredWidth: 210
                Layout.fillHeight: true
                color: Qt.alpha(Colors.surface, 0.35)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 2

                    SectionLabel { text: "WALLHAVEN" }
                    Repeater {
                        model: win.sources.filter(s => s.kind === "wallhaven")
                        delegate: SourceEntry { required property var modelData; source: modelData }
                    }
                    SectionLabel { text: "GITHUB" }
                    Repeater {
                        model: win.sources.filter(s => s.kind === "github")
                        delegate: SourceEntry { required property var modelData; source: modelData }
                    }
                    Item { Layout.fillHeight: true }
                    Text {
                        Layout.fillWidth: true
                        Layout.margins: 8
                        text: "Downloads go to\n~/Pictures/Wallpapers"
                        color: Qt.alpha(Colors.textMuted, 0.7)
                        font.family: Colors.fontFamily
                        font.pixelSize: 10
                        lineHeight: 1.2
                    }
                }
            }

            // ----- grid -----
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 14
                spacing: 10

                // search + filters
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 19
                        color: Colors.surface
                        border.width: search.activeFocus ? 1.5 : 0
                        border.color: Colors.accent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10
                            Text {
                                text: String.fromCodePoint(0xF0349)
                                color: search.activeFocus ? Colors.accent : Colors.textMuted
                                font.family: Colors.fontFamily
                                font.pixelSize: 15
                            }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                color: Colors.text
                                selectionColor: Colors.accent
                                selectedTextColor: Colors.background
                                font.family: Colors.fontFamily
                                font.pixelSize: 13
                                clip: true
                                // GitHub filters as you type; Wallhaven searches on Enter
                                onTextChanged: if (win.isGithub) win.query = text
                                Keys.onReturnPressed: { win.query = text; win.page = 1; if (!win.isGithub) win.reload(); grid.forceActiveFocus() }
                                Keys.onEnterPressed: { win.query = text; win.page = 1; if (!win.isGithub) win.reload(); grid.forceActiveFocus() }
                                Keys.onEscapePressed: grid.forceActiveFocus()
                                Text {
                                    visible: search.text.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.isGithub ? "Filter by name" : "Search Wallhaven (Enter)"
                                    color: Colors.textMuted
                                    font: search.font
                                }
                            }
                        }
                    }

                    Chip {
                        visible: !win.isGithub
                        glyph: 0xF03D8
                        label: "Match theme"
                        active: win.matchTheme
                        onClicked: { win.matchTheme = !win.matchTheme; win.page = 1; win.reload() }
                    }
                    Chip {
                        glyph: 0xF0450
                        onClicked: win.reload()
                    }
                }

                // GitHub folders
                ListView {
                    visible: win.isGithub && win.githubFolders.length > 1
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    orientation: ListView.Horizontal
                    spacing: 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: [""].concat(win.githubFolders)
                    delegate: Chip {
                        required property string modelData
                        small: true
                        label: modelData === "" ? "All" : modelData.split("/").slice(-2).join("/")
                        active: win.folder === modelData
                        onClicked: win.folder = modelData
                    }
                }

                // the grid
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridView {
                        id: grid
                        anchors.fill: parent
                        clip: true
                        focus: true
                        model: win.items
                        currentIndex: win.current
                        onCurrentIndexChanged: win.current = currentIndex
                        boundsBehavior: Flickable.StopAtBounds
                        keyNavigationEnabled: true
                        readonly property int cols: Math.max(2, Math.floor(width / 200))
                        cellWidth: Math.floor(width / cols)
                        cellHeight: Math.round(cellWidth * 0.62)
                        Keys.onReturnPressed: win.act("set")
                        Keys.onEnterPressed: win.act("set")

                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            width: grid.cellWidth
                            height: grid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 6
                                radius: 14
                                color: Colors.surface
                                clip: true
                                border.width: cell.index === win.current ? 2 : 0
                                border.color: Colors.accent

                                Image {
                                    id: thumb
                                    anchors.fill: parent
                                    anchors.margins: cell.index === win.current ? 3 : 0
                                    source: cell.modelData.thumb
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 480
                                    visible: false
                                }
                                // rounded corners (clip alone keeps them square)
                                Rectangle {
                                    id: thumbMask
                                    anchors.fill: thumb
                                    radius: cell.index === win.current ? 11 : 14
                                    visible: false
                                    layer.enabled: true
                                }
                                MultiEffect {
                                    anchors.fill: thumb
                                    source: thumb
                                    maskEnabled: true
                                    maskSource: thumbMask
                                    opacity: thumb.status === Image.Ready ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: thumb.status !== Image.Ready
                                    text: thumb.status === Image.Error ? "Couldn't load" : "…"
                                    color: Colors.textMuted
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 12
                                }
                                // info on hover
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 8
                                    visible: cellArea.containsMouse && infoText.text !== ""
                                    width: infoText.implicitWidth + 16
                                    height: 22
                                    radius: 11
                                    color: Qt.alpha(Colors.background, 0.85)
                                    Text {
                                        id: infoText
                                        anchors.centerIn: parent
                                        text: [cell.modelData.resolution, cell.modelData.size].filter(s => s).join(" · ")
                                        color: Colors.text
                                        font.family: Colors.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }
                                }
                                MouseArea {
                                    id: cellArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.current = cell.index; grid.forceActiveFocus() }
                                    onDoubleClicked: { win.current = cell.index; win.act("set") }
                                }
                            }
                        }
                    }

                    // loading / errors / empty
                    Text {
                        anchors.centerIn: parent
                        visible: win.loading || win.error !== "" || win.items.length === 0
                        width: Math.min(parent.width - 40, 460)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: win.loading ? "Loading…"
                            : win.error !== "" ? win.error
                            : "Nothing here"
                        color: win.error !== "" ? Colors.danger : Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }
                }

                // pages + status
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: win.status !== "" ? win.status
                            : win.isGithub ? win.githubShown.length + " images · " + win.source.id
                            : "wallhaven.cc"
                        elide: Text.ElideMiddle
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                    Chip { glyph: 0xF0141; small: true; enabled: win.page > 1; onClicked: win.goPage(win.page - 1) }
                    Text {
                        text: win.page + " / " + win.lastPage
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                    Chip { glyph: 0xF0142; small: true; enabled: win.page < win.lastPage; onClicked: win.goPage(win.page + 1) }
                }
            }

            // ----- preview + actions -----
            Rectangle {
                visible: win.width >= 1000
                Layout.preferredWidth: 300
                Layout.fillHeight: true
                color: Qt.alpha(Colors.surface, 0.35)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12
                    visible: !!win.selectedItem

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: width * 0.62
                        radius: 14
                        color: Colors.surface
                        clip: true
                        Image {
                            id: big
                            anchors.fill: parent
                            source: win.selectedItem ? win.selectedItem.thumb : ""
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 600
                            visible: false
                        }
                        Rectangle { id: bigMask; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true }
                        MultiEffect { anchors.fill: parent; source: big; maskEnabled: true; maskSource: bigMask }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: win.selectedItem ? win.selectedItem.name : ""
                        elide: Text.ElideMiddle
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: win.selectedItem ? [win.selectedItem.resolution, win.selectedItem.size, win.selectedItem.folder || ""].filter(s => s).join(" · ") : ""
                        elide: Text.ElideRight
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                    }
                    // its main colors (Wallhaven)
                    Row {
                        visible: !!win.selectedItem && win.selectedItem.colors.length > 0
                        spacing: 6
                        Repeater {
                            model: win.selectedItem ? win.selectedItem.colors : []
                            delegate: Rectangle {
                                required property string modelData
                                width: 18; height: 18; radius: 9
                                color: modelData
                                border.width: 1
                                border.color: Qt.alpha(Colors.text, 0.15)
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 2 }

                    ActionButton { primary: true; glyph: 0xF02E9; label: "Set wallpaper"; hint: "keeps the colors"; onClicked: win.act("set") }
                    ActionButton { glyph: 0xF03D8; label: "Set + theme from it"; hint: "new colors"; onClicked: win.act("theme") }
                    ActionButton {
                        glyph: 0xF021F
                        label: "Use for a theme"
                        hint: presetList.visible ? "pick one" : "preset wallpaper"
                        onClicked: presetList.visible = !presetList.visible
                    }
                    Flow {
                        id: presetList
                        visible: false
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: win.presets
                            delegate: Chip {
                                required property string modelData
                                small: true
                                label: win.prettyPreset(modelData)
                                onClicked: { presetList.visible = false; win.act("preset:" + modelData) }
                            }
                        }
                    }
                    ActionButton { glyph: 0xF01DA; label: "Save only"; onClicked: win.act("save") }
                    ActionButton {
                        glyph: 0xF03CC
                        label: "Open source page"
                        onClicked: if (win.selectedItem) Quickshell.execDetached(["xdg-open", win.selectedItem.page])
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    // ---------- pieces ----------
    component SectionLabel: Text {
        Layout.topMargin: 12
        Layout.leftMargin: 10
        Layout.bottomMargin: 4
        color: Colors.textMuted
        font.family: Colors.fontFamily
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    component SourceEntry: Rectangle {
        id: entry
        property var source
        readonly property bool active: win.source.id === entry.source.id
        Layout.fillWidth: true
        implicitHeight: 34
        radius: 17
        color: active ? Qt.alpha(Colors.accent, 0.18) : entryArea.containsMouse ? Colors.surface : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10
            Text {
                text: String.fromCodePoint(entry.source.icon || 0xF02A4)
                color: entry.active ? Colors.accent : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 15
            }
            Text {
                Layout.fillWidth: true
                text: entry.source.label
                elide: Text.ElideRight
                color: entry.active ? Colors.text : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 12
                font.weight: entry.active ? Font.Bold : Font.Medium
            }
        }
        MouseArea {
            id: entryArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: win.pickSource(entry.source)
        }
    }

    component Chip: Rectangle {
        id: chip
        property int glyph: 0
        property string label: ""
        property bool active: false
        property bool small: false
        signal clicked()
        implicitWidth: chipRow.implicitWidth + (small ? 20 : 26)
        implicitHeight: small ? 28 : 38
        radius: height / 2
        opacity: enabled ? 1 : 0.4
        color: active ? Colors.accent : chipArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 7
            Text {
                visible: chip.glyph !== 0
                anchors.verticalCenter: parent.verticalCenter
                text: chip.glyph !== 0 ? String.fromCodePoint(chip.glyph) : ""
                color: chip.active ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: chip.small ? 13 : 15
            }
            Text {
                visible: chip.label !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                color: chip.active ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: chip.small ? 11 : 12
                font.weight: Font.DemiBold
            }
        }
        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    component ActionButton: Rectangle {
        id: btn
        property int glyph
        property string label
        property string hint: ""
        property bool primary: false
        signal clicked()
        readonly property bool busy: win.busyAction !== ""
        Layout.fillWidth: true
        implicitHeight: 42
        radius: 21
        opacity: busy ? 0.5 : 1
        color: primary ? (btnArea.containsMouse ? Qt.lighter(Colors.accent, 1.1) : Colors.accent)
                       : btnArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        Behavior on color { ColorAnimation { duration: 120 } }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10
            Text {
                text: String.fromCodePoint(btn.glyph)
                color: btn.primary ? Colors.background : Colors.accent
                font.family: Colors.fontFamily
                font.pixelSize: 15
            }
            Text {
                Layout.fillWidth: true
                text: btn.label
                elide: Text.ElideRight
                color: btn.primary ? Colors.background : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 12
                font.weight: Font.Bold
            }
            Text {
                visible: btn.hint !== ""
                text: btn.hint
                color: btn.primary ? Qt.alpha(Colors.background, 0.75) : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 10
            }
        }
        MouseArea {
            id: btnArea
            anchors.fill: parent
            enabled: !btn.busy
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
