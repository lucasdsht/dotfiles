pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

// The file manager window (Super+E). A normal Hyprland window, themed like
// the pill. Layout: sidebar | path bar + files (grid or list) | preview.
//
// Keys: Enter open · Backspace up · Alt+Left/Right back/forward
//       Ctrl+F search · Ctrl+L type a path · Ctrl+H hidden files
//       Ctrl+1/2 grid/list · Ctrl+P preview · F2 rename · Delete trash
//       Ctrl+C/X/V copy/cut/paste · Ctrl+A all · Ctrl+Shift+N new folder
//       Ctrl+T terminal here · type letters to jump · Esc clear
FloatingWindow {
    id: win

    title: "Files"
    visible: false
    color: Colors.background
    implicitWidth: 1180
    implicitHeight: 720
    minimumSize: Qt.size(720, 420)

    readonly property string home: Quickshell.env("HOME")
    readonly property string trashDir: home + "/.local/share/Trash/files"

    // ---------- state ----------
    property string cwd: home
    property var items: []              // [{ name, path, isDir, isLink, size, mtime, ext, hidden, git }]
    property var backStack: []
    property var forwardStack: []
    property bool showHidden: false
    property string viewMode: "grid"    // "grid" | "list"
    property bool showPreview: true
    // the preview pane only fits when the window is wide enough
    readonly property bool previewVisible: showPreview && width >= 1000
    property string query: ""
    property bool recursive: false      // search below cwd with fd
    property var searchResults: []
    property var selected: ({})         // path -> true
    property int cursor: -1             // index in `visible items` with keyboard focus
    property var clip: ({ mode: "", paths: [] })   // internal copy/cut
    property string branch: ""          // git branch of cwd
    property string freeSpace: ""
    property string status: ""          // transient message

    readonly property var shown: {
        if (win.recursive && win.query.length >= 2) return win.searchResults
        const q = win.query.toLowerCase()
        return q.length === 0 ? win.items : win.items.filter(i => i.name.toLowerCase().includes(q))
    }
    readonly property var selectedPaths: Object.keys(win.selected)
    readonly property var selectedItems: win.shown.filter(i => win.selected[i.path])
    readonly property var focusItem: win.cursor >= 0 && win.cursor < win.shown.length ? win.shown[win.cursor] : null

    // ---------- open / navigate ----------
    function open(path) {
        if (path) win.navigate(path, true)
        win.visible = true
        keys.forceActiveFocus()
    }

    function navigate(path, record) {
        path = path.replace(/\/+$/, "") || "/"
        if (path === win.cwd) { win.reload(); return }
        if (record !== false) {
            win.backStack = [...win.backStack, win.cwd]
            win.forwardStack = []
        }
        win.cwd = path
        win.query = ""
        win.recursive = false
        win.selected = ({})
        win.cursor = -1
        win.reload()
    }

    function up() {
        if (win.cwd === "/") return
        const parent = win.cwd.substring(0, win.cwd.lastIndexOf("/")) || "/"
        const from = win.cwd
        win.navigate(parent)
        win.pendingFocus = from   // put the cursor on the folder we came from
    }
    function back() {
        if (win.backStack.length === 0) return
        const prev = win.backStack[win.backStack.length - 1]
        win.backStack = win.backStack.slice(0, -1)
        win.forwardStack = [...win.forwardStack, win.cwd]
        win.navigate(prev, false)
    }
    function forward() {
        if (win.forwardStack.length === 0) return
        const next = win.forwardStack[win.forwardStack.length - 1]
        win.forwardStack = win.forwardStack.slice(0, -1)
        win.backStack = [...win.backStack, win.cwd]
        win.navigate(next, false)
    }

    // Enter / double-click
    function activate(item) {
        if (!item) return
        if (item.isDir) win.navigate(item.path)
        else Quickshell.execDetached(["xdg-open", item.path])
    }

    // ---------- listing ----------
    property string pendingFocus: ""

    function reload() {
        lister.running = false
        lister.running = true
        gitInfo.running = false
        gitInfo.running = true
        dfProc.running = false
        dfProc.running = true
    }

    // find prints: type-following-links, type, size, mtime, name
    Process {
        id: lister
        command: ["bash", "-c",
            "find \"$1\" -mindepth 1 -maxdepth 1 -printf '%Y\\t%y\\t%s\\t%T@\\t%f\\n' 2>/dev/null; " +
            "echo '---'; for d in \"$1\"/*/ \"$1\"/.[!.]*/; do [ -e \"$d.git\" ] && basename \"$d\"; done 2>/dev/null",
            "_", win.cwd]
        stdout: StdioCollector {
            onStreamFinished: {
                const [list, gitPart] = this.text.split("---\n")
                const repos = new Set((gitPart || "").split("\n").filter(s => s))
                const out = []
                for (const line of list.split("\n")) {
                    const f = line.split("\t")
                    if (f.length < 5) continue
                    const name = f.slice(4).join("\t")
                    const hidden = name.startsWith(".")
                    if (hidden && !win.showHidden) continue
                    const isDir = f[0] === "d"
                    const dot = name.lastIndexOf(".")
                    out.push({
                        name: name,
                        path: (win.cwd === "/" ? "" : win.cwd) + "/" + name,
                        isDir: isDir,
                        isLink: f[1] === "l",
                        size: parseInt(f[2]) || 0,
                        mtime: parseFloat(f[3]) || 0,
                        ext: !isDir && dot > 0 ? name.slice(dot + 1).toLowerCase() : "",
                        hidden: hidden,
                        git: isDir && repos.has(name)
                    })
                }
                out.sort((a, b) => (b.isDir - a.isDir)
                    || a.name.localeCompare(b.name, undefined, { numeric: true, sensitivity: "base" }))
                win.items = out
                // keep selection only for things that still exist
                const keep = {}
                for (const i of out) if (win.selected[i.path]) keep[i.path] = true
                win.selected = keep
                if (win.pendingFocus) {
                    const idx = win.shown.findIndex(i => i.path === win.pendingFocus)
                    if (idx >= 0) win.setCursor(idx)
                    win.pendingFocus = ""
                }
                if (win.cursor >= win.shown.length) win.cursor = win.shown.length - 1
            }
        }
    }

    Process {
        id: gitInfo
        command: ["git", "-C", win.cwd, "rev-parse", "--abbrev-ref", "HEAD"]
        stdout: StdioCollector { onStreamFinished: win.branch = this.text.trim() }
        onExited: code => { if (code !== 0) win.branch = "" }
    }

    Process {
        id: dfProc
        command: ["bash", "-c", "df -h --output=avail \"$1\" | tail -1", "_", win.cwd]
        stdout: StdioCollector { onStreamFinished: win.freeSpace = this.text.trim() }
    }

    onShowHiddenChanged: win.reload()

    // Pick up changes made by other programs: cheap poll of the folder's mtime
    property string _dirStamp: ""
    Timer {
        interval: 2000
        repeat: true
        running: win.visible
        onTriggered: stamp.running = true
    }
    Process {
        id: stamp
        command: ["stat", "-c", "%Y", win.cwd]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = this.text.trim()
                if (win._dirStamp !== "" && s !== win._dirStamp) win.reload()
                win._dirStamp = s
            }
        }
    }
    onCwdChanged: win._dirStamp = ""

    // recursive search with fd (respects .gitignore, includes hidden with -H when shown)
    Process {
        id: finder
        command: ["fd", "--max-results", "300", "--ignore-case", "--color", "never"]
                 .concat(win.showHidden ? ["--hidden"] : [])
                 .concat(["--", win.query, win.cwd])
        stdout: StdioCollector {
            onStreamFinished: {
                const base = win.cwd === "/" ? "/" : win.cwd + "/"
                win.searchResults = this.text.split("\n").filter(s => s).map(p => {
                    const isDir = p.endsWith("/")
                    const path = p.replace(/\/$/, "")
                    const name = path.slice(path.lastIndexOf("/") + 1)
                    const dot = name.lastIndexOf(".")
                    return {
                        name: name, rel: path.startsWith(base) ? path.slice(base.length) : path,
                        path: path, isDir: isDir, isLink: false, size: 0, mtime: 0,
                        ext: !isDir && dot > 0 ? name.slice(dot + 1).toLowerCase() : "",
                        hidden: name.startsWith("."), git: false
                    }
                })
            }
        }
    }
    Timer {
        id: searchDebounce
        interval: 180
        onTriggered: { finder.running = false; if (win.recursive && win.query.length >= 2) finder.running = true }
    }
    onQueryChanged: { win.cursor = win.shown.length > 0 && win.query ? 0 : -1; searchDebounce.restart() }
    onRecursiveChanged: searchDebounce.restart()

    // ---------- selection ----------
    function setCursor(i) {
        if (win.shown.length === 0) { win.cursor = -1; return }
        win.cursor = Math.max(0, Math.min(win.shown.length - 1, i))
        filesView.ensureVisible(win.cursor)
    }

    function selectOnly(i) {
        const it = win.shown[i]
        win.selected = it ? ({ [it.path]: true }) : ({})
        win.anchorIndex = i
        win.setCursor(i)
    }
    property int anchorIndex: -1

    function toggleSelect(i) {
        const it = win.shown[i]
        if (!it) return
        const s = Object.assign({}, win.selected)
        if (s[it.path]) delete s[it.path]; else s[it.path] = true
        win.selected = s
        win.anchorIndex = i
        win.setCursor(i)
    }

    function rangeSelect(i) {
        const a = win.anchorIndex < 0 ? i : win.anchorIndex
        const s = {}
        for (let k = Math.min(a, i); k <= Math.max(a, i); k++) s[win.shown[k].path] = true
        win.selected = s
        win.setCursor(i)
    }

    function selectAll() {
        const s = {}
        for (const i of win.shown) s[i.path] = true
        win.selected = s
    }

    // Items an action applies to: the selection, else the cursor item
    function targets() {
        if (win.selectedPaths.length > 0) return win.selectedPaths
        return win.focusItem ? [win.focusItem.path] : []
    }

    // ---------- file operations ----------
    Component {
        id: opComponent
        Process {
            property bool reloadAfter: true
            property string doneMessage: ""
            stderr: StdioCollector { id: errOut }
            onExited: code => {
                if (code !== 0) win.flash("Failed: " + (errOut.text.trim().split("\n")[0] || "exit " + code))
                else if (doneMessage) win.flash(doneMessage)
                if (reloadAfter) win.reload()
                destroy()
            }
        }
    }

    function run(cmd, message) {
        const p = opComponent.createObject(win, { command: cmd, doneMessage: message || "" })
        p.running = true
    }

    function flash(msg) { win.status = msg; statusTimer.restart() }
    Timer { id: statusTimer; interval: 3000; onTriggered: win.status = "" }

    function copySel(mode) {
        const paths = win.targets()
        if (paths.length === 0) return
        win.clip = { mode: mode, paths: paths }
        win.flash((mode === "cut" ? "Cut " : "Copied ") + paths.length + (paths.length === 1 ? " item" : " items"))
    }

    // Copies get " (1)", " (2)"... when the name is taken; cutting into the same folder does nothing.
    function paste() {
        if (win.clip.paths.length === 0) return
        const script = `
            dest="$1"; mode="$2"; shift 2
            for src in "$@"; do
              base=$(basename -- "$src"); target="$dest/$base"
              if [ "$mode" = cut ] && [ "$(dirname -- "$src")" = "$dest" ]; then continue; fi
              if [ -e "$target" ]; then
                if [ -d "$src" ]; then stem="$base"; ext=""
                else stem="\${base%.*}"; ext="\${base##*.}"
                     if [ "$stem" = "$base" ] || [ -z "$stem" ]; then stem="$base"; ext=""; else ext=".$ext"; fi
                fi
                n=1; while [ -e "$dest/$stem ($n)$ext" ]; do n=$((n+1)); done
                target="$dest/$stem ($n)$ext"
              fi
              if [ "$mode" = cut ]; then mv -- "$src" "$target"; else cp -r -- "$src" "$target"; fi || exit 1
            done`
        const n = win.clip.paths.length
        win.run(["bash", "-c", script, "_", win.cwd, win.clip.mode].concat(win.clip.paths),
                (win.clip.mode === "cut" ? "Moved " : "Pasted ") + n + (n === 1 ? " item" : " items"))
        if (win.clip.mode === "cut") win.clip = { mode: "", paths: [] }
    }

    function trash() {
        const paths = win.targets()
        if (paths.length === 0) return
        if (win.cwd.startsWith(win.trashDir)) { win.flash("Already in the trash"); return }
        win.run(["gio", "trash", "--"].concat(paths),
                "Moved " + paths.length + (paths.length === 1 ? " item" : " items") + " to trash")
        win.selected = ({})
    }

    function emptyTrash() { win.run(["gio", "trash", "--empty"], "Trash emptied") }

    function rename(item, newName) {
        win.pendingFocus = win.cwd + "/" + newName
        win.run(["mv", "-n", "--", item.path, win.cwd + "/" + newName], "Renamed")
    }

    function newFolder(name) {
        win.pendingFocus = win.cwd + "/" + name
        win.run(["mkdir", "--", win.cwd + "/" + name], "Created " + name)
    }

    function exists(name) { return win.items.some(i => i.name === name) }

    function uniqueName(base) {
        if (!win.exists(base)) return base
        let n = 2
        while (win.exists(base + " " + n)) n++
        return base + " " + n
    }

    // ---------- developer extras ----------
    function terminalHere() {
        const dir = win.focusItem && win.focusItem.isDir && win.selectedPaths.length <= 1 ? win.focusItem.path : win.cwd
        Quickshell.execDetached(["kitty", "--directory", dir])
    }
    function openInNvim(item) {
        const target = item ? item.path : win.cwd
        Quickshell.execDetached(["kitty", "--directory", win.cwd, "nvim", target])
    }
    function copyPath() {
        const paths = win.targets()
        const text = paths.length > 0 ? paths.join("\n") : win.cwd
        Quickshell.execDetached(["wl-copy", "--", text])
        win.flash("Copied path")
    }

    // ---------- type-ahead ----------
    property string typed: ""
    Timer { id: typedReset; interval: 800; onTriggered: win.typed = "" }
    function typeAhead(ch) {
        win.typed += ch.toLowerCase()
        typedReset.restart()
        const start = win.typed.length === 1 ? win.cursor + 1 : Math.max(0, win.cursor)
        const n = win.shown.length
        for (let k = 0; k < n; k++) {
            const i = (start + k) % n
            if (win.shown[i].name.toLowerCase().startsWith(win.typed)) { win.selectOnly(i); return }
        }
    }

    // ---------- keyboard ----------
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const shift = event.modifiers & Qt.ShiftModifier
            const alt = event.modifiers & Qt.AltModifier
            const cols = win.viewMode === "grid" ? filesView.columns : 1
            const k = event.key
            let handled = true

            if (dialog.visible || menu.visible) { handled = false }
            else if (ctrl && k === Qt.Key_F) pathBar.focusSearch()
            else if (ctrl && k === Qt.Key_L) pathBar.editPath()
            else if (ctrl && k === Qt.Key_H) win.showHidden = !win.showHidden
            else if (ctrl && k === Qt.Key_1) win.viewMode = "grid"
            else if (ctrl && k === Qt.Key_2) win.viewMode = "list"
            else if (ctrl && k === Qt.Key_P) win.showPreview = !win.showPreview
            else if (ctrl && k === Qt.Key_A) win.selectAll()
            else if (ctrl && k === Qt.Key_C) win.copySel("copy")
            else if (ctrl && k === Qt.Key_X) win.copySel("cut")
            else if (ctrl && k === Qt.Key_V) win.paste()
            else if (ctrl && k === Qt.Key_T) win.terminalHere()
            else if (ctrl && shift && k === Qt.Key_N) dialog.ask("New folder", win.uniqueName("New folder"), name => win.newFolder(name))
            else if (ctrl && k === Qt.Key_W) win.visible = false
            else if (alt && k === Qt.Key_Left) win.back()
            else if (alt && k === Qt.Key_Right) win.forward()
            else if (alt && k === Qt.Key_Up) win.up()
            else if (k === Qt.Key_Backspace) win.up()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.activate(win.focusItem)
            else if (k === Qt.Key_Delete) win.trash()
            else if (k === Qt.Key_F2 && win.focusItem) {
                const it = win.focusItem
                dialog.ask("Rename", it.name, name => win.rename(it, name), it.isDir ? -1 : it.name.lastIndexOf("."))
            }
            else if (k === Qt.Key_Escape) {
                if (win.query) win.query = ""
                else if (win.selectedPaths.length) win.selected = ({})
                else win.visible = false
            }
            else if (k === Qt.Key_Right) shift ? win.rangeSelect(win.cursor + 1) : win.selectOnly(win.cursor + 1)
            else if (k === Qt.Key_Left) shift ? win.rangeSelect(Math.max(0, win.cursor - 1)) : win.selectOnly(Math.max(0, win.cursor - 1))
            else if (k === Qt.Key_Down) shift ? win.rangeSelect(win.cursor + cols) : win.selectOnly(win.cursor < 0 ? 0 : win.cursor + cols)
            else if (k === Qt.Key_Up) shift ? win.rangeSelect(Math.max(0, win.cursor - cols)) : win.selectOnly(Math.max(0, win.cursor - cols))
            else if (k === Qt.Key_Home) win.selectOnly(0)
            else if (k === Qt.Key_End) win.selectOnly(win.shown.length - 1)
            else if (!ctrl && !alt && event.text.length === 1 && event.text.trim().length === 1) win.typeAhead(event.text)
            else handled = false

            event.accepted = handled
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Sidebar {
                Layout.fillHeight: true
                Layout.preferredWidth: 210
                fm: win
            }

            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Qt.alpha(Colors.border, 0.4) }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                PathBar {
                    id: pathBar
                    Layout.fillWidth: true
                    fm: win
                    onDone: keys.forceActiveFocus()
                }

                FilesView {
                    id: filesView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    fm: win
                    onContextMenu: (item, x, y) => menu.openAt(item, mapToItem(keys, x, y))
                }

                StatusBar {
                    Layout.fillWidth: true
                    fm: win
                }
            }

            Rectangle {
                visible: win.previewVisible
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Qt.alpha(Colors.border, 0.4)
            }

            PreviewPane {
                visible: win.previewVisible
                Layout.fillHeight: true
                Layout.preferredWidth: 300
                fm: win
            }
        }

        ContextMenu {
            id: menu
            fm: win
            onClosed: keys.forceActiveFocus()
            onRename: item => dialog.ask("Rename", item.name, name => win.rename(item, name),
                                         item.isDir ? -1 : item.name.lastIndexOf("."))
            onNewFolder: dialog.ask("New folder", win.uniqueName("New folder"), name => win.newFolder(name))
        }

        NameDialog {
            id: dialog
            fm: win
            onClosed: keys.forceActiveFocus()
        }
    }

    // Closed by the compositor (Super+C): mark it hidden so Super+E reopens it
    onClosed: win.visible = false

    Component.onCompleted: win.reload()
}
