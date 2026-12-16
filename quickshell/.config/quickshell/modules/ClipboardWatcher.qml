import Quickshell
import Quickshell.Io
import QtQuick

// Records the clipboard into cliphist for the clipboard panel. Lives once in
// shell.qml (not in the pill, which exists once per screen) so nothing is
// stored twice. One watcher per type, as cliphist recommends; one that dies
// or couldn't start (e.g. not installed yet) is retried every 10 s.
Scope {
    Process {
        id: textWatcher
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
        running: true
    }
    Process {
        id: imageWatcher
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: true
    }
    Timer {
        interval: 10000
        repeat: true
        running: !textWatcher.running || !imageWatcher.running
        onTriggered: {
            if (!textWatcher.running) textWatcher.running = true
            if (!imageWatcher.running) imageWatcher.running = true
        }
    }
}
