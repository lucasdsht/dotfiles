import Quickshell
import Quickshell.Io
import QtQuick
import "../theme"

// Sets the wallpaper through the awww daemon (swww-compatible) and recolors
// everything with matugen. Draws nothing: the pill's Appearance surface is
// the picker.
Scope {
    id: root

    readonly property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string presetsDir: Quickshell.env("HOME") + "/.config/matugen/presets"
    readonly property string schemeWallpaperDir: presetsDir + "/wallpapers"

    property string current: ""        // wallpaper path last set from here
    property string activeScheme: ""   // preset id last applied from here

    function shellQuote(str) {
        return "'" + str.replace(/'/g, "'\\''") + "'"
    }

    // The login screen (system/sddm) shows the same wallpaper: its
    // "background" file is made writable for you by system/sddm/install.sh.
    readonly property string sddmBackground: "/usr/share/sddm/themes/pill/background"
    function syncLogin(quotedImg) {
        const dst = shellQuote(root.sddmBackground)
        return " && { [ -w " + dst + " ] && cat " + quotedImg + " > " + dst + " || true; }"
    }

    // "light" | "dark": the mode of the colors on screen now
    function currentMode() {
        return Colors.background.hslLightness > 0.5 ? "light" : "dark"
    }

    // Wallpaper + colors generated from it, light or dark (default: the
    // current mode, so picking a wallpaper doesn't flip it)
    function set(path, mode) {
        root.current = path
        root.activeScheme = ""
        const quoted = shellQuote(path)
        Quickshell.execDetached(["bash", "-c",
            "awww img " + quoted + " --transition-type wipe && " +
            "matugen image " + quoted + " -m " + (mode === "light" ? "light" : mode === "dark" ? "dark" : root.currentMode()) +
            " --source-color-index 0" + root.syncLogin(quoted)])
    }

    // Just the image: the current colors stay (the wallpaper browser's "Set")
    function setImage(path) {
        root.current = path
        const quoted = shellQuote(path)
        Quickshell.execDetached(["bash", "-c",
            "awww img " + quoted + " --transition-type wipe" + root.syncLogin(quoted)])
    }

    // Make an image a preset's wallpaper (replaces the file, or the link a
    // light preset has to its dark twin's), then apply that preset
    function useForScheme(id, path) {
        const dst = shellQuote(root.schemeWallpaperDir + "/" + id + ".png")
        Quickshell.execDetached(["bash", "-c",
            "cp --remove-destination " + shellQuote(path) + " " + dst])
        // give the copy a moment before awww reads it
        schemeDelay.scheme = id
        schemeDelay.restart()
    }
    Timer { id: schemeDelay; property string scheme; interval: 600; onTriggered: root.applyScheme(scheme) }

    // A preset colorscheme + its matching wallpaper
    function applyScheme(id) {
        root.activeScheme = id
        root.current = ""
        const json = shellQuote(root.presetsDir + "/" + id + ".json")
        const img = shellQuote(root.schemeWallpaperDir + "/" + id + ".png")
        Quickshell.execDetached(["bash", "-c",
            "awww img " + img + " --transition-type wipe && matugen json " + json + root.syncLogin(img)])
    }

    // Random wallpaper from wallpaperDir
    function next() { picker.running = true }

    // awww-daemon exits harmlessly if one is already running for this session
    Component.onCompleted: Quickshell.execDetached(["awww-daemon"])

    Process {
        id: picker
        command: ["bash", "-c",
            "find \"$1\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' " +
            "-o -iname '*.png' -o -iname '*.webp' \\) | shuf -n1", "_", root.wallpaperDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = this.text.trim()
                if (path.length > 0) root.set(path)
            }
        }
    }
}
