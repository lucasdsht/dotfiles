pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Live theme. Colors come from $XDG_STATE_HOME/quickshell/theme.json, which
// matugen writes (templates/quickshell-theme.json). The file is watched, so a
// new wallpaper or colorscheme fades in without restarting the shell.
// The values below are the fallback when the file doesn't exist yet (Nord).
Singleton {
    id: root

    readonly property string themeFile:
        (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
        + "/quickshell/theme.json"

    readonly property int transitionMs: 400

    property color background:  "#2e3440"
    property color surface:     "#3b4252"
    property color surfaceAlt:  "#434c5e"
    property color border:      "#4c566a"
    property color text:        "#eceff4"
    property color textMuted:   "#d8dee9"
    property color accent:      "#88c0d0"
    property color danger:      "#bf616a"
    property color warning:     "#ebcb8b"
    property color success:     "#a3be8c"

    readonly property color overlay: "#000000aa"

    Behavior on background { ColorAnimation { duration: root.transitionMs } }
    Behavior on surface    { ColorAnimation { duration: root.transitionMs } }
    Behavior on surfaceAlt { ColorAnimation { duration: root.transitionMs } }
    Behavior on border     { ColorAnimation { duration: root.transitionMs } }
    Behavior on text       { ColorAnimation { duration: root.transitionMs } }
    Behavior on textMuted  { ColorAnimation { duration: root.transitionMs } }
    Behavior on accent     { ColorAnimation { duration: root.transitionMs } }
    Behavior on danger     { ColorAnimation { duration: root.transitionMs } }
    Behavior on warning    { ColorAnimation { duration: root.transitionMs } }
    Behavior on success    { ColorAnimation { duration: root.transitionMs } }

    readonly property int radius:        10
    readonly property int radiusSmall:   6
    readonly property int borderWidth:   1

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize:      13

    readonly property var keys: ["background", "surface", "surfaceAlt", "border", "text",
                                 "textMuted", "accent", "danger", "warning", "success"]

    // The theme from theme.json. While previewing, the visible colors differ
    // from this and endPreview() goes back to it.
    property var committed: ({})
    property bool previewing: false

    function setAll(t) {
        for (const k of root.keys)
            if (typeof t[k] === "string" && t[k].length > 0) root[k] = t[k]
    }

    function apply(raw) {
        let t
        try {
            t = JSON.parse(raw)
        } catch (e) {
            // matugen may be mid-write; the next change event will bring a full file
            console.warn("Colors: ignoring unparsable theme.json:", e)
            return
        }
        root.committed = t
        root.previewing = false
        root.setAll(t)
    }

    // Show a theme in the shell only (nothing is written, kitty/GTK don't change)
    function preview(t) {
        if (!t) return
        root.previewing = true
        root.setAll(t)
    }

    function endPreview() {
        if (!root.previewing) return
        root.previewing = false
        root.setAll(root.committed)
    }

    // Turn matugen color data (a preset file, or `matugen --json hex` output)
    // into the shell's color keys. Same mapping as templates/quickshell-theme.json.
    function fromMatugen(m) {
        const c = m && m.colors
        if (!c) return null
        const pick = (name) => {
            const v = c[name] && (c[name].default || c[name].dark)
            return v ? (v.hex || v.color) : undefined
        }
        return {
            background: pick("background"),
            surface:    pick("surface_container"),
            surfaceAlt: pick("surface_container_high"),
            border:     pick("outline"),
            text:       pick("on_background"),
            textMuted:  pick("on_surface_variant"),
            accent:     pick("primary"),
            danger:     pick("error"),
            warning:    "#e0af68",
            success:    "#9ece6a"
        }
    }

    FileView {
        id: themeView
        path: root.themeFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.apply(text())
        // A missing file can't be watched: poll until matugen creates it
        onLoadFailed: retry.start()
    }

    Timer {
        id: retry
        interval: 1000
        onTriggered: themeView.reload()
    }
}
