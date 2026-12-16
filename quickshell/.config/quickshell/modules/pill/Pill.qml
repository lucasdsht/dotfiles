pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray as Tray   // namespaced: its Status enum would hide our Status singleton
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "../../theme"

// The whole shell is this one pill at the top centre. It morphs between:
//   rest     workspaces + clock
//   hover    + date, volume, network, battery     (mouse over it)
//   osd      volume / brightness level            (for a moment after a change)
//   surface  launcher, power menu, ...            (opened by keybind or click)
// Width, height and corner radius each follow a spring, and every face is laid
// out at its final size and revealed by the clipping pill, so text never
// re-wraps during the morph.
PanelWindow {
    id: win

    // ---- tuning ----
    readonly property int topGap: 8
    readonly property int restH: 32
    readonly property int hoverH: 40
    readonly property int hoverPadY: 6   // extra room above and below the hover view
    readonly property int windowClearance: 12 // space between the hover pill and windows
    // the resting pill sits centered on where the hover pill will be, so
    // hovering grows it evenly up and down
    readonly property real restY: topGap + hoverPadY + (hoverH - restH) / 2
    readonly property int hyprGapsOut: 20     // gaps_out in hypr/hyprland.lua
    readonly property int padX: 16
    readonly property int hoverDelay: 120     // ms before hover expands
    readonly property int leaveDelay: 350     // ms before it shrinks back
    readonly property int osdDuration: 1400
    readonly property int toastDuration: 5000 // when the app doesn't say

    // ---- motion ----
    // 1 = default; 0.5 = twice as slow (good for watching the morph), 2 = snappier
    readonly property real animSpeed: 1.0
    readonly property real springStiffness: 190 * animSpeed * animSpeed
    readonly property real springDamping: 0.72      // < 1 overshoots a little
    readonly property int contentOutMs: Math.round(90 / animSpeed)
    readonly property int contentDelayMs: Math.round(110 / animSpeed) // let the shape move first
    readonly property int contentInMs: Math.round(260 / animSpeed)

    // The Notifications service (history, DND, toast queue)
    required property var notifications
    // The Wallpaper service (set wallpaper, apply presets)
    required property var wallpaper

    // There's one pill per screen (shell.qml sets `screen`). Toasts and the
    // volume / brightness popup only show on the pill of the focused monitor,
    // and keybinds open panels there. With no focused monitor known yet, the
    // first screen's pill stands in.
    readonly property var monitor: Hyprland.monitorFor(win.screen)
    readonly property bool active: Quickshell.screens.length <= 1
        || (Hyprland.focusedMonitor ? !!win.monitor && win.monitor.name === Hyprland.focusedMonitor.name
                                    : win.screen === Quickshell.screens[0])
    signal opened()   // a panel opened here: shell.qml closes the other screens' panels

    // The polkit agent (shell.qml): its requests open the "polkit" panel
    property var polkit: null

    // ---- state ----
    property string surface: ""               // "" | launcher | power | notifications | dashboard | appearance | clipboard | screenshot | traymenu | media
    property string osdKind: ""               // "" | "volume" | "brightness"
    property real osdValue: 0
    property bool hoverOpen: false
    property bool pointerInside: false

    // The newest queued notification is shown as a toast ("+N" for the rest)
    readonly property var toast: win.active && notifications.queue.length > 0
        ? notifications.queue[notifications.queue.length - 1] : null

    readonly property string mode: surface !== "" ? surface
                                 : osdKind !== "" ? "osd"
                                 : toast ? "toast"
                                 : hoverOpen ? "hover" : "rest"

    // a fullscreen window on this screen hides its pill
    readonly property bool hidden: win.monitor && win.monitor.activeWorkspace
        ? win.monitor.activeWorkspace.hasFullscreen : false

    function open(name) {
        win.surface = name
        win.hoverOpen = false
        const s = win.surfaceItem(name)
        if (s) s.reset()
        win.opened()
    }
    function close() {
        // closing an admin prompt (Esc, Cancel, click outside) cancels it,
        // so the app asking isn't left waiting
        if (win.surface === "polkit" && win.polkit && win.polkit.isActive && win.polkit.flow)
            win.polkit.flow.cancelAuthenticationRequest()
        win.surface = ""
    }
    // Appearance surface on a given tab ("wallpapers" | "themes"); toggles if already there
    function toggleAppearance(tab) {
        if (win.surface === "appearance" && appearance.tab === tab) return win.close()
        win.open("appearance")
        appearance.reset(tab)
    }

    function openDashboardPicker(name) {
        win.open("dashboard")
        dashSurface.picker = name
    }
    function toggle(name) { win.surface === name ? win.close() : win.open(name) }

    // A tray app's menu, drawn in the pill
    property var trayItem: null
    function openTrayMenu(item) {
        win.trayItem = item
        win.open("traymenu")
    }
    // every tray app: many (Spotify, Discord, Steam) always report Passive,
    // so hiding those would empty the tray
    readonly property var trayItems: Tray.SystemTray.items.values

    // AppIndicator apps (Spotify, ...) have no click action, only a menu, so
    // left click opens their menu. They're known by their D-Bus path,
    // /org/ayatana/NotificationItem/<id>, which the tray API doesn't expose.
    property var menuOnlyIds: ({})
    function trayKey(id) { return String(id).replace(/[^A-Za-z0-9]/g, "_") }
    function isMenuOnly(item) { return item.onlyMenu || !!win.menuOnlyIds[win.trayKey(item.id)] }
    // Left click on a tray icon: focus the app's window (switching to its
    // workspace); with no window open, activate the app, or show its menu
    // when it has no click action. The tray doesn't say which window is the
    // app's, so its title / id are matched against the window class.
    function trayLeftClick(item) {
        // "spotify-client" -> "spotify"; Electron ids like "chrome_status_icon_1" are useless
        const names = [item.title, item.id, String(item.id).replace(/[-_]client$/, "")]
            .filter(n => !String(n).startsWith("chrome_status_icon"))
        win.focusApp(names, () => {
            if (win.isMenuOnly(item) && item.hasMenu) win.openTrayMenu(item)
            else item.activate()
        })
    }

    // Focus the window of an app known only by names (tray title, MPRIS
    // identity, desktop entry...), matched against window classes; switches
    // to its workspace. Calls fallback() when no window matches.
    property var focusRequest: null
    function focusApp(names, fallback) {
        win.focusRequest = { names: names, fallback: fallback }
        appWindows.running = true
    }
    Process {
        id: appWindows
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                const req = win.focusRequest
                win.focusRequest = null
                if (!req) return
                const norm = t => String(t || "").toLowerCase().replace(/[^a-z0-9]/g, "")
                const keys = req.names.map(norm).filter(k => k.length > 1)
                let clients = []
                try { clients = JSON.parse(this.text) } catch (e) {}
                const match = clients.find(c => [c.class, c.initialClass].map(norm).some(cls =>
                    cls.length > 1 && keys.some(k => k === cls || k.startsWith(cls) || cls.startsWith(k))))
                if (match) {
                    Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ window = "address:${match.address}" })`
                                                        : `focuswindow address:${match.address}`)
                    win.hoverOpen = false
                } else if (req.fallback) {
                    req.fallback()
                }
            }
        }
    }

    onTrayItemsChanged: trayScan.running = true
    Component.onCompleted: trayScan.running = true
    Process {
        id: trayScan
        command: ["busctl", "--user", "--json=short", "get-property", "org.kde.StatusNotifierWatcher",
                  "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ids = {}
                try {
                    for (const entry of JSON.parse(this.text).data) {
                        const m = entry.match(/\/org\/ayatana\/NotificationItem\/([^/]+)/)
                        if (m) ids[win.trayKey(m[1])] = true
                    }
                } catch (e) {}
                win.menuOnlyIds = ids
            }
        }
    }

    function showOsd(kind, value) {
        if (!win.active) return
        win.osdKind = kind
        win.osdValue = Math.max(0, Math.min(1, value))
        osdTimer.restart()
    }

    function surfaceItem(name) {
        return name === "launcher" ? launcher
             : name === "power" ? power
             : name === "notifications" ? notifSurface
             : name === "dashboard" ? dashSurface
             : name === "appearance" ? appearance
             : name === "clipboard" ? clipboard
             : name === "screenshot" ? screenshot
             : name === "traymenu" ? trayMenu
             : name === "media" ? mediaSurface
             : name === "polkit" ? polkitSurface
             : null
    }

    // Target size for each mode
    readonly property size targetSize: {
        switch (win.mode) {
        case "rest":     return Qt.size(restFace.implicitWidth + 2 * padX, restH)
        case "hover":    return Qt.size(hoverFace.implicitWidth + 2 * padX, hoverH + 2 * hoverPadY)
        case "osd":      return Qt.size(280, hoverH)
        case "toast":    return Qt.size(toastFace.width, toastFace.height)
        default:         const s = win.surfaceItem(win.mode)
                         return s ? Qt.size(s.implicitWidth, s.implicitHeight) : Qt.size(200, restH)
        }
    }
    readonly property real targetRadius: win.mode === "rest" || win.mode === "hover" || win.mode === "osd"
                                         ? win.targetSize.height / 2 : 22

    // ---- window ----
    // Full-screen overlay so a click anywhere can close a surface. The mask keeps
    // it click-through: only the pill takes input, or the whole screen while a
    // surface is open (the catcher below then closes it).
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:pill"
    WlrLayershell.keyboardFocus: win.surface !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region { item: win.surface !== "" ? catcher : pill }

    MouseArea {
        id: catcher
        anchors.fill: parent
        onClicked: win.close()
    }

    // Reserves the strip under the pill so windows start below it.
    // Takes no input (empty mask) and draws nothing.
    PanelWindow {
        screen: win.screen
        anchors { top: true; left: true; right: true }
        implicitHeight: 1
        // room for the hover pill + windowClearance below it (minus the gaps_out
        // Hyprland already adds on top of this zone)
        exclusiveZone: win.topGap + win.hoverH + 2 * win.hoverPadY + win.windowClearance - win.hyprGapsOut
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell:pill-zone"
    }

    // ---- volume OSD: only on real changes, not when the value first arrives ----
    property real _lastVolume: -1
    property bool _lastMuted: false

    Connections {
        target: Status.audioReady ? Status.sink.audio : null
        function onVolumeChanged() {
            const v = Status.volume
            if (win._lastVolume >= 0 && Math.abs(v - win._lastVolume) > 0.004)
                win.showOsd("volume", v)
            win._lastVolume = v
        }
        function onMutedChanged() {
            if (win._lastVolume >= 0 && Status.muted !== win._lastMuted)
                win.showOsd("volume", Status.muted ? 0 : Status.volume)
            win._lastMuted = Status.muted
        }
    }
    // Seed the last-known values once audio is available
    Timer {
        interval: 500
        running: win._lastVolume < 0
        repeat: true
        onTriggered: if (Status.audioReady) {
            win._lastVolume = Status.volume
            win._lastMuted = Status.muted
        }
    }

    // Toast lifetime: the newest one's timeout (the app's, toastDuration, or
    // criticalDuration for a critical one). When it runs out, every queued
    // toast leaves together, so a burst never keeps the pill busy; they all
    // stay in the history. A new arrival restarts it, hovering the pill pauses it.
    readonly property int criticalDuration: 10000
    readonly property bool toastCritical: !!win.toast && win.toast.urgency === NotificationUrgency.Critical
    Timer {
        id: toastTimer
        interval: win.toastCritical ? win.criticalDuration
                : win.toast && win.toast.expireTimeout > 0 ? win.toast.expireTimeout
                : win.toastDuration
        running: !!win.toast && !win.pointerInside && win.mode === "toast"
        onTriggered: win.notifications.dismissAllPopups()
    }
    onToastChanged: toastTimer.restart()

    Timer {
        id: osdTimer
        interval: win.osdDuration
        onTriggered: win.osdKind = ""
    }

    // brightnessctl -m prints: device,class,current,percent%,max
    Process {
        id: brightnessRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = parseInt((this.text.split(",")[3] || "").replace("%", ""))
                if (!isNaN(pct)) win.showOsd("brightness", pct / 100)
            }
        }
    }
    function showBrightness() { brightnessRead.running = true }

    // ---- hover with a small delay both ways ----
    Timer { id: hoverIn;  interval: win.hoverDelay; onTriggered: win.hoverOpen = true }
    Timer { id: hoverOut; interval: win.leaveDelay; onTriggered: win.hoverOpen = false }

    // ---- springs ----
    Spring { id: springW; target: win.targetSize.width;  stiffness: win.springStiffness; damping: win.springDamping }
    Spring { id: springH; target: win.hidden ? 0 : win.targetSize.height
             stiffness: win.springStiffness * 0.9; damping: win.springDamping }   // height lags a touch
    Spring { id: springR; target: win.targetRadius; stiffness: win.springStiffness; damping: 1 }
    Spring { id: springY; target: win.hidden ? -win.restH - win.topGap
                                 : win.mode === "rest" ? win.restY : win.topGap
             stiffness: win.springStiffness; damping: 1 }

    Rectangle {
        id: pill

        x: Math.round((win.width - width) / 2)
        y: springY.value
        width: Math.max(0, springW.value)
        height: Math.max(0, springH.value)
        radius: Math.min(springR.value, height / 2)
        // translucent while small, opaque when a toast or surface sits over windows
        color: Qt.alpha(Colors.background, win.mode === "rest" || win.mode === "hover" || win.mode === "osd" ? 0.94 : 1)
        border.width: 1
        border.color: Qt.alpha(Colors.border, 0.5)
        clip: true

        HoverHandler {
            onHoveredChanged: {
                win.pointerInside = hovered
                if (hovered) { hoverOut.stop(); if (win.surface === "") hoverIn.restart() }
                else         { hoverIn.stop();  hoverOut.restart() }
            }
        }

        // A face is visible only in its own mode; it fades instead of popping.
        // A face is shown only in its own mode. Leaving: quick fade. Entering:
        // wait for the shape to start morphing, then fade in while sliding
        // down and scaling up a little from the top edge.
        component Face: Item {
            id: face
            property string forMode
            readonly property bool shown: win.mode === forMode
            property real slide: -8

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            transformOrigin: Item.Top
            transform: Translate { y: face.slide }

            opacity: 0
            scale: 0.95
            visible: opacity > 0
            enabled: shown

            states: State {
                name: "shown"
                when: face.shown
                PropertyChanges { face.opacity: 1; face.scale: 1; face.slide: 0 }
            }

            transitions: [
                Transition {
                    to: "shown"
                    SequentialAnimation {
                        PauseAnimation { duration: win.contentDelayMs }
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; duration: win.contentInMs; easing.type: Easing.OutCubic }
                            NumberAnimation { properties: "scale,slide"; duration: win.contentInMs; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }
                },
                Transition {
                    from: "shown"
                    NumberAnimation { properties: "opacity,scale,slide"; duration: win.contentOutMs; easing.type: Easing.InCubic }
                }
            ]
        }

        // ---------- rest ----------
        Face {
            id: restFace
            forMode: "rest"
            implicitWidth: restRow.implicitWidth
            width: implicitWidth
            height: win.restH

            Row {
                id: restRow
                anchors.centerIn: parent
                spacing: 14
                Workspaces { anchors.verticalCenter: parent.verticalCenter; monitor: win.monitor }
                PillText { text: Status.time; font.weight: Font.ExtraBold }

                // music playing
                MediaBars {
                    visible: Media.playing
                    anchors.verticalCenter: parent.verticalCenter
                    playing: Media.playing
                }

                // unread notifications
                Rectangle {
                    visible: win.notifications.unseen > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6; height: 6; radius: 3
                    color: Colors.accent
                }
            }
        }

        // ---------- hover ----------
        Face {
            id: hoverFace
            forMode: "hover"
            implicitWidth: hoverRow.implicitWidth
            width: implicitWidth
            height: win.hoverH + 2 * win.hoverPadY

            Row {
                id: hoverRow
                anchors.centerIn: parent
                spacing: 14

                Workspaces { anchors.verticalCenter: parent.verticalCenter; interactive: true; monitor: win.monitor }

                // clock + date: opens the dashboard
                Island {
                    hoverable: true
                    onClicked: win.open("dashboard")
                    PillText { text: Status.time; font.weight: Font.ExtraBold }
                    PillText { text: Status.date; muted: true; font.weight: Font.Medium }
                }

                // now playing: art + title open the media panel, button plays/pauses
                Island {
                    visible: Media.hasPlayer
                    spacing: 0

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: nowRow.implicitWidth + 14
                        implicitHeight: 24

                        Row {
                            id: nowRow
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4
                            spacing: 8

                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20; height: 20
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: Qt.alpha(Colors.text, 0.08)
                                    visible: hoverArt.status !== Image.Ready
                                    PillText {
                                        anchors.centerIn: parent
                                        text: Icons.music
                                        font.pixelSize: 11
                                        muted: true
                                    }
                                }
                                Image {
                                    id: hoverArt
                                    anchors.fill: parent
                                    source: Media.artUrl
                                    sourceSize.width: 40
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    visible: false
                                }
                                Rectangle { id: hoverArtMask; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
                                MultiEffect {
                                    anchors.fill: parent
                                    visible: hoverArt.status === Image.Ready
                                    source: hoverArt
                                    maskEnabled: true
                                    maskSource: hoverArtMask
                                    // spins slowly while playing, like a record
                                    RotationAnimation on rotation {
                                        running: Media.playing
                                        from: 0; to: 360
                                        duration: 12000
                                        loops: Animation.Infinite
                                    }
                                }
                            }

                            PillText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Media.title
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                width: Math.min(implicitWidth, 150)
                                elide: Text.ElideRight
                                color: nowArea.containsMouse ? Colors.accent : Colors.text
                            }
                        }

                        MouseArea {
                            id: nowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.open("media")
                            onWheel: wheel => wheel.angleDelta.y > 0 ? Media.next() : Media.previous()
                        }
                    }

                    PillButton {
                        icon: Media.playing ? Icons.pause : Icons.play
                        onClicked: Media.toggle()
                    }
                }

                // system status
                Island {
                    spacing: 2
                    PillButton {
                        icon: Status.volumeIcon
                        label: Status.muted ? "mute" : Math.round(Status.volume * 100) + "%"
                        onClicked: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                        onScrolled: up => Quickshell.execDetached(["wpctl", "set-volume", "-l", "1",
                                        "@DEFAULT_AUDIO_SINK@", up ? "5%+" : "5%-"])
                    }
                    PillButton {
                        icon: Status.networkIcon
                        onClicked: win.openDashboardPicker("wifi")
                    }
                    PillButton {
                        visible: Status.hasBattery
                        icon: Status.batteryIcon
                        label: Math.round(Status.batteryLevel * 100) + "%"
                        warn: Status.batteryLevel < 0.2 && !Status.charging
                    }
                }

                // system tray: left click opens the app, right click its menu,
                // middle click its secondary action
                Island {
                    visible: win.trayItems.length > 0
                    spacing: 2

                    Repeater {
                        model: win.trayItems
                        delegate: Rectangle {
                            id: trayBtn
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26
                            height: 24
                            radius: 12
                            color: trayArea.containsMouse ? Qt.alpha(Colors.text, 0.08) : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }

                            TrayIcon {
                                anchors.centerIn: parent
                                item: trayBtn.modelData
                                size: 16
                            }
                            MouseArea {
                                id: trayArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                onClicked: mouse => {
                                    const it = trayBtn.modelData
                                    if (mouse.button === Qt.MiddleButton) it.secondaryActivate()
                                    else if (mouse.button === Qt.RightButton) {
                                        if (it.hasMenu) win.openTrayMenu(it)
                                        else it.activate()
                                    } else win.trayLeftClick(it)
                                }
                                onWheel: wheel => trayBtn.modelData.scroll(wheel.angleDelta.y, false)
                            }
                        }
                    }
                }

                // actions
                Island {
                    spacing: 2
                    PillButton {
                        icon: win.notifications.doNotDisturb ? Icons.bellOff : Icons.bell
                        badge: win.notifications.unseen > 0
                        onClicked: win.open("notifications")
                    }
                    PillButton {
                        icon: Icons.camera
                        onClicked: win.open("screenshot")
                    }
                    PillButton {
                        icon: Icons.power
                        danger: true
                        onClicked: win.open("power")
                    }
                }
            }
        }

        // ---------- osd ----------
        Face {
            forMode: "osd"
            width: 280
            height: win.hoverH

            Row {
                anchors.centerIn: parent
                spacing: 12

                PillText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.osdKind === "brightness" ? Icons.brightness
                        : Status.muted ? Icons.volumeMute : Status.volumeIcon
                    font.pixelSize: 16
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 180
                    height: 6
                    radius: 3
                    color: Qt.alpha(Colors.textMuted, 0.25)

                    Rectangle {
                        width: parent.width * win.osdValue
                        height: parent.height
                        radius: 3
                        color: Colors.accent
                        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }

                PillText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    text: Math.round(win.osdValue * 100)
                    horizontalAlignment: Text.AlignRight
                    muted: true
                }
            }
        }

        // ---------- toast ----------
        Face {
            id: toastFace
            forMode: "toast"
            width: 400
            height: toastCard.implicitHeight + 28

            NotifCard {
                id: toastCard
                anchors.fill: parent
                anchors.margins: 14
                // Keep showing the last one while the pill shrinks back, so the
                // card doesn't go blank. A plain copy: the notification object
                // itself is deleted once dismissed.
                property var last: null
                notification: win.toast || last
                arrived: win.toast ? win.notifications.arrivedAt(win.toast) : arrived
                visible: !!notification
                onNotificationChanged: {
                    const t = win.toast
                    if (t) last = { appName: t.appName, appIcon: t.appIcon, image: t.image, summary: t.summary,
                                    body: t.body, urgency: t.urgency, actions: [] }
                }
                onActivated: if (win.toast) { win.notifications.activate(win.toast); win.notifications.dismissPopup(win.toast) }
                onClosed: if (win.toast) win.notifications.dismissPopup(win.toast)
            }

            // older ones still queued (they leave with this one)
            PillText {
                visible: win.notifications.queue.length > 1
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                text: "+" + (win.notifications.queue.length - 1)
                muted: true
                font.pixelSize: 11
            }
        }

        // ---------- surfaces ----------
        Face {
            forMode: "launcher"
            width: launcher.implicitWidth
            height: launcher.implicitHeight
            LauncherSurface { id: launcher; anchors.fill: parent; onDone: win.close() }
        }

        Face {
            forMode: "clipboard"
            width: clipboard.implicitWidth
            height: clipboard.implicitHeight
            ClipboardSurface { id: clipboard; anchors.fill: parent; onDone: win.close() }
        }

        Face {
            forMode: "screenshot"
            width: screenshot.implicitWidth
            height: screenshot.implicitHeight
            ScreenshotSurface { id: screenshot; anchors.fill: parent; onDone: win.close() }
        }

        Face {
            forMode: "traymenu"
            width: trayMenu.implicitWidth
            height: trayMenu.implicitHeight
            TrayMenuSurface { id: trayMenu; anchors.fill: parent; item: win.trayItem; onDone: win.close() }
        }

        Face {
            forMode: "polkit"
            width: polkitSurface.implicitWidth
            height: polkitSurface.implicitHeight
            PolkitSurface {
                id: polkitSurface
                anchors.fill: parent
                flow: win.polkit ? win.polkit.flow : null
                onDone: win.close()
            }
        }

        Face {
            forMode: "media"
            width: mediaSurface.implicitWidth
            height: mediaSurface.implicitHeight
            MediaSurface {
                id: mediaSurface
                anchors.fill: parent
                onDone: win.close()
                onOpenApp: player => {
                    win.close()
                    win.focusApp([player.desktopEntry, player.identity], () => { if (player.canRaise) player.raise() })
                }
            }
        }

        Face {
            forMode: "appearance"
            width: appearance.implicitWidth
            height: appearance.implicitHeight
            AppearanceSurface {
                id: appearance
                anchors.fill: parent
                wallpaper: win.wallpaper
                shown: win.surface === "appearance"
                onDone: win.close()
            }
        }

        Face {
            forMode: "dashboard"
            width: dashSurface.implicitWidth
            height: dashSurface.implicitHeight
            DashboardSurface {
                id: dashSurface
                anchors.fill: parent
                notifications: win.notifications
                shown: win.surface === "dashboard"
                onDone: win.close()
                onOpenNotifications: win.open("notifications")
                onOpenPower: win.open("power")
            }
        }

        Face {
            forMode: "notifications"
            width: notifSurface.implicitWidth
            height: notifSurface.implicitHeight
            NotificationsSurface {
                id: notifSurface
                anchors.fill: parent
                notifications: win.notifications
                onDone: win.close()
            }
        }

        Face {
            forMode: "power"
            width: power.implicitWidth
            height: power.implicitHeight
            PowerSurface { id: power; anchors.fill: parent; onDone: win.close() }
        }
    }

    component PillText: Text {
        property bool muted: false
        color: muted ? Colors.textMuted : Colors.text
        font.family: Colors.fontFamily
        font.pixelSize: 13
    }

    // Icon + optional label, with a soft hover highlight; click and scroll are optional
    component PillButton: Rectangle {
        id: btn
        property string icon
        property string label: ""
        property int maxLabelWidth: 1000
        property bool warn: false
        property bool danger: false      // tinted red on hover (power)
        property bool badge: false       // small accent dot (unread)
        signal clicked()
        signal scrolled(bool up)

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: label !== "" ? btnRow.implicitWidth + 16 : 26
        implicitHeight: 24
        radius: 12
        color: btnArea.containsMouse ? Qt.alpha(btn.danger ? Colors.danger : Colors.text, btn.danger ? 0.15 : 0.08) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: 5
            PillText {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.icon
                font.pixelSize: 15
                // with a number beside it the number leads, the icon steps back
                color: btn.warn ? Colors.danger
                     : btnArea.containsMouse ? (btn.danger ? Colors.danger : Colors.accent)
                     : btn.label !== "" ? Colors.textMuted : Colors.text
            }
            PillText {
                anchors.verticalCenter: parent.verticalCenter
                visible: btn.label !== ""
                text: btn.label
                font.pixelSize: 12
                font.weight: Font.DemiBold
                width: Math.min(implicitWidth, btn.maxLabelWidth)
                elide: Text.ElideRight
            }
        }

        Rectangle {
            visible: btn.badge
            width: 6; height: 6; radius: 3
            color: Colors.accent
            x: parent.width / 2 + 3
            y: 3
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
            onWheel: wheel => btn.scrolled(wheel.angleDelta.y > 0)
        }
    }

}
