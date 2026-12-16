pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import QtQuick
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

    // ---- state ----
    property string surface: ""               // "" | launcher | power | notifications | dashboard | appearance | clipboard | screenshot
    property string osdKind: ""               // "" | "volume" | "brightness"
    property real osdValue: 0
    property bool hoverOpen: false
    property bool pointerInside: false

    // The oldest queued notification is shown as a toast
    readonly property var toast: notifications.queue.length > 0 ? notifications.queue[0] : null

    readonly property string mode: surface !== "" ? surface
                                 : osdKind !== "" ? "osd"
                                 : toast ? "toast"
                                 : hoverOpen ? "hover" : "rest"

    readonly property bool hidden: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.hasFullscreen : false

    function open(name) {
        win.surface = name
        win.hoverOpen = false
        const s = win.surfaceItem(name)
        if (s) s.reset()
    }
    function close() { win.surface = "" }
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

    function showOsd(kind, value) {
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
             : null
    }

    // Target size for each mode
    readonly property size targetSize: {
        switch (win.mode) {
        case "rest":     return Qt.size(restFace.implicitWidth + 2 * padX, restH)
        case "hover":    return Qt.size(hoverFace.implicitWidth + 2 * padX, hoverH)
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
        anchors { top: true; left: true; right: true }
        implicitHeight: 1
        exclusiveZone: win.restH + win.topGap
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

    // Toast lifetime: the app's timeout, or toastDuration. A critical one stays
    // until dismissed, unless others are waiting: then it gives way after
    // criticalDuration (it's still in the history). Hovering the pill pauses it.
    readonly property int criticalDuration: 10000
    readonly property bool toastCritical: !!win.toast && win.toast.urgency === NotificationUrgency.Critical
    Timer {
        id: toastTimer
        interval: win.toastCritical ? win.criticalDuration
                : win.toast && win.toast.expireTimeout > 0 ? win.toast.expireTimeout
                : win.toastDuration
        running: !!win.toast && !win.pointerInside && win.mode === "toast"
                 && (!win.toastCritical || win.notifications.queue.length > 1)
        onTriggered: win.notifications.dismissPopup(win.toast)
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
    Spring { id: springY; target: win.hidden ? -win.restH - win.topGap : win.topGap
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
                Workspaces { anchors.verticalCenter: parent.verticalCenter }
                PillText { text: Status.time; font.bold: true }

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
            height: win.hoverH

            Row {
                id: hoverRow
                anchors.centerIn: parent
                spacing: 16

                Workspaces { anchors.verticalCenter: parent.verticalCenter; interactive: true }

                // the clock opens the dashboard
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: clockRow.implicitWidth
                    implicitHeight: clockRow.implicitHeight

                    Row {
                        id: clockRow
                        spacing: 8
                        PillText { text: Status.time; font.bold: true }
                        PillText { text: Status.date; muted: true }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.open("dashboard")
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    PillButton {
                        icon: Status.volumeIcon
                        label: Status.muted ? "mute" : Math.round(Status.volume * 100) + "%"
                        onClicked: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                        onScrolled: up => Quickshell.execDetached(["wpctl", "set-volume", "-l", "1",
                                        "@DEFAULT_AUDIO_SINK@", up ? "5%+" : "5%-"])
                    }
                    PillButton {
                        icon: Status.networkIcon
                        label: Status.networkName
                        maxLabelWidth: 90
                    }
                    PillButton {
                        visible: Status.hasBattery
                        icon: Status.batteryIcon
                        label: Math.round(Status.batteryLevel * 100) + "%"
                        warn: Status.batteryLevel < 0.2 && !Status.charging
                    }
                    PillButton {
                        icon: win.notifications.doNotDisturb ? Icons.bellOff : Icons.bell
                        label: win.notifications.unseen > 0 ? String(win.notifications.unseen) : ""
                        onClicked: win.open("notifications")
                    }
                    PillButton {
                        icon: Icons.camera
                        onClicked: win.open("screenshot")
                    }
                    PillButton {
                        icon: Icons.power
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
                // keep the last one while fading out so the card doesn't go blank
                property var last: null
                notification: win.toast || last
                arrived: win.notifications.arrivedAt(notification)
                visible: !!notification
                onNotificationChanged: if (win.toast) last = win.toast
                onActivated: { win.notifications.activate(notification); win.notifications.dismissPopup(notification) }
                onClosed: win.notifications.dismissPopup(notification)
            }

            // more waiting behind this one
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

    // Icon + optional label; click and scroll are optional
    component PillButton: Item {
        id: btn
        property string icon
        property string label: ""
        property int maxLabelWidth: 1000
        property bool warn: false
        signal clicked()
        signal scrolled(bool up)

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: btnRow.implicitWidth
        implicitHeight: 24

        Row {
            id: btnRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            PillText {
                text: btn.icon
                font.pixelSize: 15
                color: btn.warn ? Colors.danger : btnArea.containsMouse ? Colors.accent : Colors.text
            }
            PillText {
                visible: btn.label !== ""
                text: btn.label
                muted: true
                width: Math.min(implicitWidth, btn.maxLabelWidth)
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
            onWheel: wheel => btn.scrolled(wheel.angleDelta.y > 0)
        }
    }
}
