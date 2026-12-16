import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import "../theme"

// A real session lock: it uses the ext-session-lock-v1 protocol
// (same one hyprlock uses), so the screen stays locked and painted
// solid even if this process crashes or quickshell exits.
Scope {
    id: root

    property bool locked: false
    property string password: ""
    property string errorText: ""
    property bool authenticating: false
    property string wallpaper: ""     // what awww shows, read when locking
    property var wallpapers: ({})     // per output: { "eDP-1": "/path", ... }
    // this screen's wallpaper, or the first one found
    function wallpaperFor(screen) {
        return (screen && root.wallpapers[screen.name]) || root.wallpaper
    }
    property var notifications: null  // the Notifications service (history)

    function lock() {
        if (sessionLock.locked) return
        password = ""
        errorText = ""
        wallpaperQuery.running = true
        sessionLock.locked = true
    }

    function tryUnlock() {
        if (password.length === 0 || authenticating) return
        authenticating = true
        errorText = ""
        pam.start()
    }

    // "eDP-1: 1920x1080, scale: 1, currently displaying: image: /path"
    Process {
        id: wallpaperQuery
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/image: (.+)$/m)
                if (m) root.wallpaper = m[1].trim()
                // one line per output (": eDP-1: ...")
                const per = {}
                for (const line of this.text.split("\n")) {
                    const o = line.match(/^:?\s*([^:\s]+):.*image: (.+)$/)
                    if (o) per[o[1]] = o[2].trim()
                }
                root.wallpapers = per
            }
        }
    }

    PamContext {
        id: pam

        // Uses the "login" PAM service by default. Recommended: create
        // /etc/pam.d/quickshell (see README step 4) and uncomment this.
        // config: "quickshell"

        onPamMessage: {
            // pam_unix's password prompt shows up as a required response;
            // just answer it with whatever is currently typed
            if (pam.responseRequired) {
                pam.respond(root.password)
            }
        }

        onCompleted: (result) => {
            authenticating = false

            if (result === PamResult.Success) {
                root.password = ""
                root.errorText = ""
                sessionLock.locked = false
            } else if (result === PamResult.MaxTries) {
                root.errorText = "Too many attempts"
                root.password = ""
            } else {
                root.errorText = "Incorrect password"
                root.password = ""
            }
        }

        onError: (error) => {
            authenticating = false
            root.errorText = "Auth error — check PAM config"
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        onLockedChanged: {
            root.locked = sessionLock.locked
        }

        WlSessionLockSurface {
            id: surface

            LockContent {
                id: lockContent
                anchors.fill: parent
                wallpaper: root.wallpaperFor(surface.screen)
                errorText: root.errorText
                authenticating: root.authenticating
                notifications: root.notifications
                onSubmit: password => { root.password = password; root.tryUnlock() }
            }

            // grab keyboard focus for this surface as soon as it exists
            Component.onCompleted: lockContent.focusInput = true
        }
    }
}
